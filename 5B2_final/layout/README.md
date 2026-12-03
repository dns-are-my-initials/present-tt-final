# Layout views

Both images show the final layout of the tile from above: 161 × 111.52 µm.
The layout itself is `tt_um_present.gds`.

**`layout_render.png`**
- Beige background: the standard cells, in 39 horizontal rows.
- Four pairs of dark vertical stripes: the metal-4 power straps (VPWR and VGND), about 39 µm apart.
  They feed thin metal-1 power rails along every cell row.
- Thin blue lines: signal wires on the metal layers above the cells.
- Short stubs on the left, right and top edges: the Tiny Tapeout I/O pins.

**`layout_gds_view.png`**
- The same layout drawn directly from the GDS file; each colour is a different manufacturing layer
  (diffusion, polysilicon, metals, vias). It looks dense because the tile is 89 % full.
