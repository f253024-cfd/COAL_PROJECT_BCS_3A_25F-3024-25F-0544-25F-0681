# Viva preparation - Super Mario Engine (read this, then read the code once per module)

Rule of the viva: you must be able to point to the line. Learn the 12 ideas below in this order.

## 0\. The 60-second story

One .COM segment. Start-up: shrink memory, allocate a second 64,000-byte segment (frame buffer), build colour tables,
mode 13h, hook INT 09h (keys) and INT 08h (timer, PIT 30 Hz). Main loop: wait for a tick (HLT), jump through
`state\_table`. A playing frame = read keys, move Mario, move enemies, resolve collisions, clock, death/flag check,
camera, clear buffer, draw, copy buffer to A000h. Exit restores both vectors, the PIT and text mode.

## 1\. .COM and memory (mario.asm, fbuf.inc)

Q: Why ORG 100h? The PSP occupies 0-FFh; code is loaded at offset 100h. CS=DS=ES=SS at start.
Q: Why a second segment? 64,000 bytes would not fit beside code+stack in 64 KB. `AH=4Ah` frees memory, `AH=48h` allocates.
Q: Why `mov sp,0FFFEh`? Stack top of the single segment.

## 2\. VGA mode 13h (video.inc)

320x200, 1 byte/pixel, segment A000h. offset = y\*320+x = (y<<8)+(y<<6)+x. Shifts are faster than MUL.
PutPixel clips with ONE unsigned compare: `cmp ax,320 / jae` rejects negatives too (they become huge).
Palette: OUT 3C8h (index) then 3C9h x3 (R,G,B, 6 bits each); `rep outsb` writes the whole table.

## 3\. Stack parameters (every procedure)

Caller pushes args left to right, `call`. Callee: `push bp / mov bp,sp`, args at \[bp+4] (last pushed), \[bp+6]...,
returns with `ret n` (n = bytes of args) so the callee cleans the stack. Registers are saved with push/pop or pusha/popa.
Example: FillRect(x,y,w,h,c): x=\[bp+12], y=\[bp+10], w=\[bp+8], h=\[bp+6], c=\[bp+4], `ret 10`.

## 4\. String instructions

ClearFrame = `rep stosw` (32000 words, AX = colour in both bytes). FlipScreen = `rep movsw` DS:SI -> ES:DI
(source = frame buffer, destination = A000h). CLD makes SI/DI count up. ResetMap/ResetEnemies = `rep movsb`.
Why a frame buffer? Drawing into video memory directly flickers; we draw all, then copy once per tick.

## 5\. Sprites (sprite.inc)

Art is text; `BuildArtTables` converts letters to palette indices IN PLACE with XLAT (AL = table\[AL], table in BX).
Index 0 is transparent (skipped). Mirroring: source column = 15 - c. Clipping: compute first/last visible column once,
skip rows outside 0..199 with the unsigned compare. Flags: bit0 mirror, bit1 tall, bit2 checkerboard (half transparent).

## 6\. Map and tiles (map.inc)

Tile = byte; offset = row*60+col, row*60 computed as (row<<6)-(row<<2). `GetTile(px,py)`: pixel -> tile via >>4.
Above/below the map = sky, beyond the sides = solid. Solid codes are 1..10 (`dec ax / cmp ax,10 / jb`).
DrawMap draws 21 columns starting at cam>>4 with pixel offset -(cam \& 15): that is the smooth one-pixel scrolling.

## 7\. Camera (camera.inc) - memorise the 4 lines

screen\_x = world\_x - camera\_x; if screen\_x>160: new = world\_x-160; clamp to 640; camera = max(camera,new); left wall.


## 8\. Interrupts (input.inc)

INT 09h: `in al,60h`; bit 7 = release; E0h = extended prefix (ignored); fake Shift (2Ah/36h) after E0 ignored;
`keys\[sc]` = held, `keys\_hit\[sc]` = new press (consumed by TestHit). End: `mov al,20h / out 20h,al` (EOI to the PIC), `iret`.
INT 08h at 30 Hz: counts ticks; accumulator +39773 overflows 18.2x/s -> only then `jmp far \[old]` (chain), else EOI ourselves.
Why: DOS clock must keep real time. PIT divisor 39773 = 1,193,182 / 30. Vector save = INT 21h AH=35h, set = AH=25h.
Cleanup restores both vectors and PIT divisor 0 (=65536).
WaitForTick uses HLT: the CPU sleeps until the next interrupt, game speed is identical on any PC.

## 9\. Fixed point and movement (player.inc)

8.8: high byte = pixels, low byte = fraction. Velocity 0180h = 1.5 px/frame. Position = whole word + fraction byte:
`add \[xf],dl` (fraction) then `mov al,dh / cbw / adc \[x],ax` (sign-extended whole part + carry). MOV and CBW keep the carry.
Gravity 0040h added every frame, capped at 0400h. Jump = -5.5 (FA80h, two's complement). Variable jump: Space released
while vy < -2.0 -> vy = -2.0. One axis at a time: move X, test tiles at the leading edge (feet-1, middle, top),
snap to the tile edge; then Y: falling tests under both feet, rising tests the head and triggers the block under the head centre.

## 10\. Collision, stomp, damage (enemies.inc)

RectOverlap(l1,t1,r1,b1,l2,t2,r2,b2) uses signed compares. Stomp = overlap AND Mario moving down AND previous feet
<= enemy\_y-8. Else hurt (unless invulnerable). Stomp chain table of 10 words, index = number of stomps this jump,
11th = 1-UP, landing resets the counter. Shell: stationary (kick +400), sliding (kills others +500), 8-frame grace
so the kick cannot hurt Mario. Enemies are 16-byte records walked with `\[bx+E\_X]` style based addressing.

## 11\. 32-bit score and decimal output (blocks.inc, video.inc)

Score = two words: `add \[lo],ax / adc \[hi],0`, clamp to 999,999 = 000F423Fh. FormatNum divides DX:AX by 10 in two DIVs
(high word first, remainder carried into the second DIV), PUSHes each digit, then POPs them in reverse = correct order.

## 12\. State machine and restart (states.inc)

`call \[state\_table+bx]` with bx = state\*2. ResetLevel (map, enemies, hero, camera, clock) vs NewGame (also score, coins, lives).
Death sequence: DYING 45 frames -> lives-1 -> LIFE LOST 60 frames or GAME OVER. Win: points by feet row -> slide ->
walk -> time x 50.

## Likely "show me the line" questions

* Where is the key-release test? Int09Handler, `test al,80h`.   \* Where is EOI? last lines of both handlers.
* Where is the camera clamp? camera.inc.   \* Where do you restore the vectors? Cleanup in input.inc.
* How does a mirrored sprite work? DrawSprite `.src` label.   \* Why `adc` after `cbw`? carry from the fraction add.
* Why can't Mario double-jump? `m\_ground` is only 1 after landing, plus the `m\_latch` fresh-press rule.
* What breaks if you forget EOI? The PIC blocks further interrupts: keyboard/timer freeze.

