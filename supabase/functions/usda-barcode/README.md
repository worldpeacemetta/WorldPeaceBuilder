# USDA barcode fallback

À Table calls this Supabase Edge Function when Open Food Facts finds no
product or returns no usable protein, carbohydrate, or fat values. The function
requires a signed-in user and checks the exact GTIN in USDA Branded Foods. It
converts complete label macros from a gram-based serving to per 100 g.

Before releasing a mobile build with this fallback, set `USDA_FDC_API_KEY` as a
secret on the app's Supabase project and deploy `usda-barcode`. Use a free
[FoodData Central key](https://fdc.nal.usda.gov/api-key-signup), stored only in
Supabase. Keep JWT verification enabled. Verify one signed-in lookup and one
unauthenticated request before publishing the build.

Run the lookup tests with Node.js 24 or newer.

```sh
node --test supabase/functions/usda-barcode/lookup.test.mjs
```
