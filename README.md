# Restaurant Sim

A 2D restaurant business simulation built in **Godot 4** + **GDScript**.

You run a restaurant like a real operator: lease and build out locations, unlock recipes, schedule weekly ingredient orders on supplier credit terms, hire cooks/waiters, manage payables, and grow popularity — or slowly collapse when credit, stock, and staff dry up.

## Requirements

- [Godot 4.3+](https://godotengine.org/download) (4.x is fine)
- Windows is the primary development target; Android/iOS exports come later

## Open the project

1. Install Godot 4
2. Open Godot → **Import** → select this folder (`Resturant`)
3. Open `project.godot`
4. Press **F5** / Play (portrait / mobile layout)

## Prototype loop

1. Start screen → **Open New Restaurant** (or **Open Saved Restaurant**)
2. Name the restaurant, pick theme + logo, start with a **$100,000 loan**
3. Home screen: tap the week/date chip to **Advance Week**; open a location or **Open New Location**
4. Inside a location: Menu, Storage, Weekly Orders, Payables, Employees, Finances/Loans
5. Set weekly ingredient schedules (amount/week at a locked unit price), finish buildout, open the location, then run the business

## Core systems already wired

| System | Behavior |
|--------|----------|
| Time | Player acts, then **Advance Week** (simulates 7 days under the hood) |
| Payroll | Created Fridays, due next Friday |
| Rent | Monthly payable per location |
| Loans | Monthly repayment payables |
| Ingredients | Weekly standing orders (X/wk at $X), BOM consumption, spoilage, supplier terms 5–30 days |
| Recipes | Starter 3, purchase, create, cook-taught |
| Labor | Owner = avg cook + waiter at $0; hired staff add tick/service capacity |
| Popularity | Per location; drives demand across the week |
| Credit | Business-wide; gates suppliers/hiring quality |
| Failure | Soft death spiral + eviction after rent 3 months past due |

## Project layout

```
data/                 # JSON catalogs (ingredients, recipes, facilities, suppliers, brand)
scenes/               # Main UI shell
scripts/
  autoload/           # Catalog, GameState
  data/               # Static definition classes
  runtime/            # Live business objects (incl. StandingOrder)
  systems/            # Inventory + day resolver
```

## Next build targets

- Richer recipe creator UI
- Location map view
- Balance pass on ticks, demand, wages, spoilage
- Android export smoke test
