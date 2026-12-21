<?php

/**
 * @file
 * Deploy hooks for CivicActions Landing Page Views.
 */

declare(strict_types=1);

use Drupal\canvas\Entity\Component;
use Drupal\canvas\Entity\Page;
use Drupal\Component\Serialization\Json;
use Drupal\Core\File\FileExists;
use Drupal\Core\File\FileSystemInterface;

/**
 * Seeds editable footer blocks, footer social links, and the 404 Canvas page.
 */
function civicactions_landing_page_views_deploy_seed_editable_site_content(): string {
  $entity_type_manager = \Drupal::entityTypeManager();
  $summary = [];

  // 1. Seed reusable basic content blocks for Footer About and Footer Contact.
  if ($entity_type_manager->hasDefinition('block_content')) {
    $block_storage = $entity_type_manager->getStorage('block_content');
    $block_definitions = [
      'c1a00001-f007-4b0a-9a01-000000000001' => [
        'info' => 'Footer: About',
        'body' => '<p>We\'re a professional services firm providing design, technology, consulting, and training services to government.</p><p>Want to help us make an impact?<br><a href="/careers/">Check out our open positions.</a></p>',
      ],
      'c1a00002-f007-4b0a-9a02-000000000002' => [
        'info' => 'Footer: Contact',
        'body' => '<p>Our mailing address is:<br>1401 Lavaca St., STE 84736<br>Austin, TX 78701</p><p><a href="tel:510-408-7510">510-408-7510</a><br><a href="mailto:contact@civicactions.com">contact@civicactions.com</a></p>',
      ],
    ];

    $created_blocks = 0;
    foreach ($block_definitions as $uuid => $definition) {
      if (!empty($block_storage->loadByProperties(['uuid' => $uuid]))) {
        continue;
      }

      $block_storage->create([
        'uuid' => $uuid,
        'type' => 'basic',
        'info' => $definition['info'],
        'status' => TRUE,
        'reusable' => TRUE,
        'field_body' => [
          'value' => $definition['body'],
          'format' => 'content_format',
        ],
      ])->save();
      $created_blocks++;
    }
    $summary[] = sprintf('created %d footer content block(s)', $created_blocks);
  }

  // 2. Seed footer-social menu links only when the menu has no items yet.
  if ($entity_type_manager->hasDefinition('menu_link_content')) {
    $menu_link_storage = $entity_type_manager->getStorage('menu_link_content');
    $existing_social_links = $menu_link_storage->loadByProperties(['menu_name' => 'footer-social']);
    if (empty($existing_social_links)) {
      $social_links = [
        'c1a00011-50c1-4b0a-9a11-000000000011' => [
          'title' => 'Watch our videos on Vimeo',
          'uri' => 'https://vimeo.com/civicactions',
          'weight' => 0,
        ],
        'c1a00012-50c1-4b0a-9a12-000000000012' => [
          'title' => 'Follow us on Bluesky',
          'uri' => 'https://bsky.app/profile/civicactions.com',
          'weight' => 1,
        ],
        'c1a00013-50c1-4b0a-9a13-000000000013' => [
          'title' => 'Follow us on X',
          'uri' => 'https://twitter.com/civicactions?lang=en',
          'weight' => 2,
        ],
        'c1a00014-50c1-4b0a-9a14-000000000014' => [
          'title' => 'Follow us on LinkedIn',
          'uri' => 'https://www.linkedin.com/company/civicactions/mycompany/',
          'weight' => 3,
        ],
      ];

      foreach ($social_links as $uuid => $link_data) {
        $menu_link_storage->create([
          'uuid' => $uuid,
          'menu_name' => 'footer-social',
          'title' => $link_data['title'],
          'link' => ['uri' => $link_data['uri']],
          'weight' => $link_data['weight'],
          'enabled' => TRUE,
        ])->save();
      }
      $summary[] = sprintf('created %d footer-social menu link(s)', count($social_links));
    }
    else {
      $summary[] = 'footer-social menu already populated';
    }
  }

  // 3. Seed editable /not-found Canvas page if missing.
  if ($entity_type_manager->hasDefinition('canvas_page')) {
    $page_uuid = 'c1a00021-4040-4b0a-9a21-000000000021';
    $page_storage = $entity_type_manager->getStorage('canvas_page');
    $alias_storage = $entity_type_manager->getStorage('path_alias');
    $existing_page = $page_storage->loadByProperties(['uuid' => $page_uuid]);
    $existing_alias = $alias_storage->loadByProperties(['alias' => '/not-found']);

    if (empty($existing_page) && empty($existing_alias)) {
      $media_id = _civicactions_landing_page_views_ensure_not_found_media();
      $components = _civicactions_landing_page_views_build_not_found_components($media_id);

      if (!empty($components)) {
        $page_values = [
          'uuid' => $page_uuid,
          'title' => 'Page not found',
          'description' => 'The requested page could not be found.',
          'status' => TRUE,
          'path' => [['alias' => '/not-found']],
          'components' => $components,
        ];

        $page = $page_storage->create($page_values);
        if ($page instanceof Page && $page->hasField('metatags')) {
          $page->set('metatags', [
            ['value' => Json::encode(['robots' => 'noindex, nofollow'])],
          ]);
        }
        $page->save();

        if (\Drupal::hasService('simple_sitemap.entity_manager')) {
          \Drupal::service('simple_sitemap.entity_manager')
            ->setSitemaps()
            ->setEntityInstanceSettings('canvas_page', (string) $page->id(), ['index' => FALSE]);
        }

        $summary[] = sprintf('created /not-found Canvas page (ID %s)', (string) $page->id());
      }
      else {
        $summary[] = 'skipped /not-found Canvas page (required SDC components not available)';
      }
    }
    else {
      $summary[] = '/not-found Canvas page already exists';
    }
  }

  return 'Seeded editable site content: ' . implode('; ', $summary) . '.';
}

/**
 * Ensures the 404 Zoom call photo exists as a managed Media image entity.
 *
 * @return int|null
 *   The media entity ID, or NULL if the source asset is unavailable.
 */
function _civicactions_landing_page_views_ensure_not_found_media(): ?int {
  $entity_type_manager = \Drupal::entityTypeManager();
  if (!$entity_type_manager->hasDefinition('media') || !$entity_type_manager->hasDefinition('file')) {
    return NULL;
  }

  $media_uuid = 'c1a00020-4040-4b0a-9a20-000000000020';
  $media_storage = $entity_type_manager->getStorage('media');
  $existing = $media_storage->loadByProperties(['uuid' => $media_uuid]);
  if (!empty($existing)) {
    $media = reset($existing);
    return (int) $media->id();
  }

  $theme_path = \Drupal::service('extension.list.theme')->getPath('omnichannel');
  $source_path = DRUPAL_ROOT . '/' . $theme_path . '/images/canvas-assets/zoom-image.png';
  if (!is_file($source_path) || !is_readable($source_path)) {
    return NULL;
  }

  $file_system = \Drupal::service('file_system');
  $directory = 'public://site-assets';
  if (!$file_system->prepareDirectory($directory, FileSystemInterface::CREATE_DIRECTORY | FileSystemInterface::MODIFY_PERMISSIONS)) {
    return NULL;
  }

  $destination = $directory . '/zoom-image.png';
  $uri = $file_system->copy($source_path, $destination, FileExists::Replace);
  if (!$uri) {
    return NULL;
  }

  $file_storage = $entity_type_manager->getStorage('file');
  $existing_files = $file_storage->loadByProperties(['uri' => $uri]);
  if (!empty($existing_files)) {
    $file = reset($existing_files);
  }
  else {
    $file = $file_storage->create([
      'uri' => $uri,
      'status' => 1,
    ]);
    $file->save();
  }

  $media = $media_storage->create([
    'uuid' => $media_uuid,
    'bundle' => 'image',
    'name' => '404 Zoom Call Photo',
    'status' => TRUE,
    'field_media_image' => [
      'target_id' => (int) $file->id(),
      'alt' => 'Funny photo of CivicActions frozen in a Zoom call',
      'width' => 759,
      'height' => 285,
    ],
  ]);
  $media->save();

  return (int) $media->id();
}

/**
 * Builds the component tree for the default /not-found Canvas page.
 *
 * Resolves component versions dynamically from installed Canvas Component
 * config entities to avoid brittle hardcoded version hashes.
 *
 * @param int|null $media_id
 *   Optional Media entity ID for the 404 illustration.
 *
 * @return array<int, array<string, mixed>>
 *   Component tree field items ready for canvas_page.components.
 */
function _civicactions_landing_page_views_build_not_found_components(?int $media_id): array {
  $required_ids = [
    'section' => 'sdc.omnichannel.section',
    'page_title' => 'sdc.omnichannel.page-title',
    'content' => 'sdc.omnichannel.content',
    'primary_page_cta' => 'sdc.omnichannel.primary-page-cta',
  ];

  $versions = [];
  foreach ($required_ids as $key => $component_id) {
    $component = Component::load($component_id);
    if (!$component instanceof Component) {
      return [];
    }
    $versions[$key] = $component->getActiveVersion();
  }

  $section_uuid = 'c1a00031-4040-4b0a-9a31-000000000031';
  $items = [
    [
      'parent_uuid' => NULL,
      'slot' => NULL,
      'uuid' => $section_uuid,
      'component_id' => $required_ids['section'],
      'component_version' => $versions['section'],
      'inputs' => Json::encode([
        'layout' => 'one',
        'padding' => 'medium',
        'alignment' => 'top',
        'background_color' => 'white',
        'width' => 'constrained',
        'narrow_content' => TRUE,
      ]),
    ],
    [
      'parent_uuid' => $section_uuid,
      'slot' => 'column_one',
      'uuid' => 'c1a00032-4040-4b0a-9a32-000000000032',
      'component_id' => $required_ids['page_title'],
      'component_version' => $versions['page_title'],
      'inputs' => Json::encode([
        'title' => '404',
        'subtitle' => "Well, that's awkward.",
        'heading_level' => 1,
        'alignment' => 'center',
      ]),
    ],
  ];

  if ($media_id !== NULL) {
    $media_component = Component::load('sdc.omnichannel.media');
    if ($media_component instanceof Component) {
      $items[] = [
        'parent_uuid' => $section_uuid,
        'slot' => 'column_one',
        'uuid' => 'c1a00033-4040-4b0a-9a33-000000000033',
        'component_id' => 'sdc.omnichannel.media',
        'component_version' => $media_component->getActiveVersion(),
        'inputs' => Json::encode([
          'image' => ['target_id' => $media_id],
        ]),
      ];
    }
  }

  $items[] = [
    'parent_uuid' => $section_uuid,
    'slot' => 'column_one',
    'uuid' => 'c1a00034-4040-4b0a-9a34-000000000034',
    'component_id' => $required_ids['content'],
    'component_version' => $versions['content'],
    'inputs' => Json::encode([
      'body' => [
        'value' => '<p class="text-align-center">We’re frozen on Zoom and can’t find the page you’re looking for.</p><p class="text-align-center">While we sign back on, here are some quick links for you:</p><ul><li><a href="/">Visit our homepage</a></li><li><a href="/careers/">View our job listings</a></li><li><a href="/insights/">Read our insights</a></li></ul>',
        'format' => 'canvas_html_block',
      ],
      'narrow' => TRUE,
    ]),
  ];

  $items[] = [
    'parent_uuid' => NULL,
    'slot' => NULL,
    'uuid' => 'c1a00035-4040-4b0a-9a35-000000000035',
    'component_id' => $required_ids['primary_page_cta'],
    'component_version' => $versions['primary_page_cta'],
    'inputs' => Json::encode([
      'title' => 'Let’s build a public success story.',
      'subtitle' => 'Get in touch to start.',
      'variant' => 'default',
      'primary_button_text' => 'Put us to work',
      'primary_button_url' => [
        'uri' => 'internal:/contact',
        'options' => [],
      ],
      'secondary_button_text' => 'Join our team',
      'secondary_button_url' => [
        'uri' => 'internal:/careers',
        'options' => [],
      ],
    ]),
  ];

  return $items;
}
