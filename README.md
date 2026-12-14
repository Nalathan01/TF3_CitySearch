# Town Search

Transport Fever 3 mod. A small button with a magnifier icon in the top mod area opens a search window.

- Type part of a town name, upper or lower case does not matter
- All current town names are read from the game each time, renamed towns included
- Results are listed with their residents (occupied residential capacity, or the capacity if nothing is occupied yet), click one to move the camera to that town
- Everything is written to the game log with the prefix `[Stadtsuche]`

Install: copy the folder `nalathan_stadtsuche` into the TF3 `mods` folder and enable it. German and English texts are included.

Tests: `lua tests/test_logic.lua` runs the search logic and the window with a mocked game API.
