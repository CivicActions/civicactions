import { test, expect, settle } from '../fixtures/site.js';

const teaserPages = [
  { path: '/', name: 'homepage' },
  { path: '/case-studies', name: 'case studies listing' },
];

for (const page of teaserPages) {
  test(`[@functional] case study teaser link names use titles on the ${page.name}`, async ({
    sitePage,
  }) => {
    await sitePage.goto(page.path, { waitUntil: 'domcontentloaded' });
    await settle(sitePage);

    const cards = sitePage.locator('.ca-case-study-teaser');
    const cardCount = await cards.count();
    expect(cardCount).toBeGreaterThan(0);

    for (let index = 0; index < cardCount; index += 1) {
      const card = cards.nth(index);
      const title = (await card.locator('.ca-case-study-teaser__title').innerText())
        .replace(/\s+/g, ' ')
        .trim();

      await expect(card.locator('.ca-case-study-teaser__link')).toHaveAccessibleName(title);
    }
  });
}

const clickTargets = [
  { name: 'image', selector: '.ca-case-study-teaser__image', x: 0.1, y: 0.1 },
  { name: 'client label', selector: '.ca-case-study-teaser__client', x: 0.5, y: 0.5 },
  { name: 'card edge', selector: '.ca-case-study-teaser__content', x: 0.98, y: 0.98 },
];

for (const target of clickTargets) {
  test(`[@functional] case study teaser ${target.name} activates the full-card link`, async ({
    sitePage,
  }) => {
    await sitePage.goto('/case-studies', { waitUntil: 'domcontentloaded' });
    await settle(sitePage);

    const cards = sitePage.locator('.ca-case-study-teaser');
    const card = cards.filter({ has: sitePage.locator(target.selector) }).first();
    await expect(card).toBeVisible();

    const clickTarget = card.locator(target.selector);
    await expect(clickTarget).toBeVisible();

    const href = await card.locator('.ca-case-study-teaser__link').getAttribute('href');
    if (!href) {
      throw new Error('Case study teaser link is missing its destination.');
    }

    const targetBox = await clickTarget.boundingBox();
    if (!targetBox) {
      throw new Error(`Case study teaser ${target.name} has no clickable bounds.`);
    }

    const destination = new URL(href, sitePage.url()).toString();
    await sitePage.mouse.click(
      targetBox.x + targetBox.width * target.x,
      targetBox.y + targetBox.height * target.y,
    );

    await expect(sitePage).toHaveURL(destination);
  });
}
