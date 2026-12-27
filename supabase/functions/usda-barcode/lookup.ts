export function normalizeGtin(value: unknown): string | null {
  if (typeof value !== "string" || !/^\d{12,14}$/.test(value)) return null;
  const sum = [...value].reverse().reduce(
    (total, digit, index) => total + Number(digit) * (index % 2 === 0 ? 1 : 3),
    0,
  );
  return sum % 10 === 0 ? value.padStart(14, "0") : null;
}

type Candidate = {
  fdcId: number;
  gtinUpc: string;
  dataType: string;
};

type BrandedFood = Candidate & {
  description?: string;
  brandName?: string;
  brandOwner?: string;
  servingSize?: number;
  servingSizeUnit?: string;
  labelNutrients?: Record<string, { value?: number }>;
};

export async function lookupUsdaBarcode(
  barcode: string,
  apiKey: string,
  request: typeof fetch = fetch,
  signal: AbortSignal = AbortSignal.timeout(3500),
) {
  const gtin = normalizeGtin(barcode);
  if (!gtin) return null;
  const queries = new Set([barcode]);
  for (const length of [12, 13, 14]) {
    const variant: string = gtin.slice(-length);
    if (variant.padStart(14, "0") === gtin) queries.add(variant);
  }

  async function get(path: string, params = new URLSearchParams()) {
    const url = new URL(path, "https://api.nal.usda.gov/fdc/v1/");
    params.set("api_key", apiKey);
    url.search = params.toString();
    const response = await request(url, { signal });
    if (!response.ok) throw new Error("USDA lookup failed");
    return await response.json();
  }

  for (const query of queries) {
    const search = await get("foods/search", new URLSearchParams({
      query,
      dataType: "Branded",
      pageSize: "25",
      sortBy: "publishedDate",
      sortOrder: "desc",
    }));
    if (!Array.isArray(search.foods)) throw new Error("Unexpected USDA search response");
    const match = (search.foods as Candidate[]).find((food) =>
      food.dataType === "Branded" && normalizeGtin(food.gtinUpc) === gtin &&
      Number.isSafeInteger(food.fdcId) && food.fdcId > 0
    );
    if (!match) continue;

    const food: BrandedFood = await get(`food/${match.fdcId}`);
    if (food.dataType !== "Branded" || normalizeGtin(food.gtinUpc) !== gtin) {
      return null;
    }
    const name = food.description?.trim();
    const grams = food.servingSize;
    if (!name || typeof grams !== "number" || !Number.isFinite(grams) ||
        grams <= 0 || !/^g(?:rm)?$/i.test(food.servingSizeUnit ?? "")) return null;

    // USDA labelNutrients are per serving. Convert only gram-based servings.
    const [kcal, protein, carbs, fat] = [
      "calories", "protein", "carbohydrates", "fat",
    ].map((key) => food.labelNutrients?.[key]?.value)
      .map((value) =>
        typeof value === "number" && Number.isFinite(value) && value >= 0
          ? value * 100 / grams
          : NaN
      );
    if (![kcal, protein, carbs, fat].every(Number.isFinite)) return null;

    return {
      name,
      brand: food.brandName?.trim() || food.brandOwner?.trim() || null,
      unit: "per100g",
      kcal,
      protein,
      carbs,
      fat,
      category: null,
    };
  }
  return null;
}
