+++
title = "Big firefights run lighter"
summary = "In a battle of five hundred men, the soldiers' share of each simulation tick is about a tenth smaller, and the worst hitches are shorter, so orders and reactions keep up better when the whole front is firing."
kind = "improved"
+++

- Men waiting in a fight, with nobody in their own sights, no enemy close by and nothing cracking past them, do their between-shots work every other tick. The moment a target shows, a round comes close or they are told to fire, they are back on every tick.
- Sight lines through smoke are now recognised as closed before anything else is checked. In a big firefight most closed sight lines are smoke, so this saves a lot of work, and who can see whom is exactly as before.
- Measured with 480 soldiers and 20 vehicles fighting on a 2 km map: soldiers' time per tick fell from 30.2 to 26.9 ms, and the median tick from 40.4 to 36.4 ms.
