+++
title = "Smoother orders for large formations"
summary = "Ordering a large formation takes less work, and the cursor responds without waiting on the squad counters."
kind = "improved"
+++

- Selection boxes, tooltips and order previews update immediately in their own drawing layer, without rebuilding every squad counter as the pointer moves.
- Camera shake keeps the existing status refresh rate. Panning, zooming, selection and commands still refresh the counters immediately.
- Combat and camera shake are unchanged.

- Large formation orders spend less time choosing ground while keeping the same cover choices, spacing and placement order.
- Soldiers spend less time checking ground and trench heights in built-up areas. Distant squads draw more efficiently with the same poses.
- Moving soldiers check visibility more efficiently, preserving the effects of smoke, doors and cover.
