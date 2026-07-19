const { PrismaClient, ProductType } = require('@prisma/client');

const prisma = new PrismaClient();

async function main() {
  const products = [
    {
      code: 'FAMILY_ANNUAL',
      type: ProductType.ANNUAL,
      externalId: process.env.APPLE_ANNUAL_PRODUCT_ID ?? 'com.hepet.family.annual',
    },
    {
      code: 'FAMILY_LIFETIME',
      type: ProductType.LIFETIME,
      externalId: process.env.APPLE_LIFETIME_PRODUCT_ID ?? 'com.hepet.family.lifetime',
    },
  ];
  for (const product of products) {
    await prisma.product.upsert({
      where: { code: product.code },
      create: { ...product, platform: 'IOS' },
      update: { ...product, platform: 'IOS', active: true },
    });
  }
}

main()
  .finally(() => prisma.$disconnect())
  .catch((error) => {
    process.stderr.write(`${error instanceof Error ? error.message : String(error)}\n`);
    process.exitCode = 1;
  });
