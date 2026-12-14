# Search

Transport Fever 3 mod. A small button with a magnifier icon in the top mod area opens a search window.

- Type part of a name, upper or lower case does not matter
- Searches towns, industries, stations, lines, depots and warehouses
- All current names are read from the game each time, renamed entries included
- Towns come first and show their population (residential capacity, the same value the game uses as town population), other entries show their type
- Click a result to move the camera there (a line jumps to its first station)
- Everything is written to the game log with the prefix `[Stadtsuche]`

Install: copy the folder `nalathan_stadtsuche` into the TF3 `mods` folder and enable it. German and English texts are included.

Tests: `lua tests/test_logic.lua` runs the search logic and the window with a mocked game API.

## Feedback and contributions

Bug reports, ideas and contributions are welcome through GitHub Issues.
