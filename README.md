# 🗺️ Osobní mapy


Tvoje oblíbená místa a místa, kam se chceš podívat – na jedné mapě.


Webová aplikace (PWA), kterou si můžeš přidat na plochu telefonu. Ukládá místa, restaurace a tipy na výlety, řadí je do seznamů a umožňuje je sdílet s přáteli.


## ✨ Co umí
- 📍 **Místa na mapě** – kategorie, ikony, hodnocení, poznámky a datum návštěvy
- 📂 **Seznamy** – vlastní i společné seznamy s pozvánkami pro přátele
- 🚗 **Výlety** – trasa se zastávkami a cestou mezi nimi
- 🎲 **Kam dnes?** – losování místa, kam vyrazit
- 📥 **Import z Google Map** a záloha (export / import)
- 📊 **Můj rok v číslech** – přehled navštívených míst
- 🔐 **Přihlášení** e-mailem nebo přes Google


## 🛠️ Technologie
- HTML, CSS a JavaScript bez frameworku
- [Leaflet](https://leafletjs.com) a OpenStreetMap
- [Supabase](https://supabase.com) – databáze, přihlášení a Edge Function (`resolve-maps-link.ts`)
- PWA – `manifest.webmanifest` a service worker (`sw.js`)


## 📁 Soubory
| Soubor | Co obsahuje |
|---|---|
| `index.html` | Celá aplikace |
| `*.sql` | Tabulky a pravidla přístupu (RLS) v Supabase – přátelé, pozvánky, výlety, soukromí |
| `resolve-maps-link.ts` | Edge Function, která převede odkaz z Google Map na souřadnice |
| `sw.js`, `manifest.webmanifest` | Instalace na plochu a rychlejší start z mezipaměti |


---
Autor: [Lukáš Pour](https://www.linkedin.com/in/pourlukas/) · [portfolio](https://portfolio.pourlukas.workers.dev)
