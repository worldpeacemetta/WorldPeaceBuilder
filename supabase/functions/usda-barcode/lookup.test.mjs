import assert from "node:assert/strict";
import test from "node:test";
import { lookupUsdaBarcode } from "./lookup.ts";

const barcode = "044000032029";
const match = { dataType: "Branded", fdcId: 123, gtinUpc: "0044000032029" };
const other = { ...match, fdcId: 456, gtinUpc: "049000028904" };

test("picks the exact GTIN and converts gram-based label values", async () => {
  const request = async (url) => {
    if (url.pathname.endsWith("/foods/search")) {
      return Response.json({ foods: [other, match] });
    }
    assert.equal(url.pathname, "/fdc/v1/food/123");
    return Response.json({
      ...match,
      description: "Cookies",
      servingSize: 25,
      servingSizeUnit: "g",
      labelNutrients: {
        calories: { value: 100 },
        protein: { value: 0 },
        carbohydrates: { value: 15 },
        fat: { value: 4 },
      },
    });
  };
  assert.deepEqual(await lookupUsdaBarcode(barcode, "test", request), {
    name: "Cookies", brand: null, unit: "per100g",
    kcal: 400, protein: 0, carbs: 60, fat: 16, category: null,
  });
});

test("rejects other products and invalid check digits", async () => {
  const request = async (url) => {
    assert.ok(url.pathname.endsWith("/foods/search"));
    return Response.json({ foods: [other] });
  };
  assert.equal(await lookupUsdaBarcode(barcode, "test", request), null);
  assert.equal(await lookupUsdaBarcode("044000032020", "test", () => {
    assert.fail("Invalid GTIN called USDA");
  }), null);
});

test("rejects a volume-based serving without a gram weight", async () => {
  const request = async (url) =>
    url.pathname.endsWith("/foods/search")
      ? Response.json({ foods: [match] })
      : Response.json({
        ...match, description: "Cookies", servingSize: 25, servingSizeUnit: "ml",
      });
  assert.equal(await lookupUsdaBarcode(barcode, "test", request), null);
});
