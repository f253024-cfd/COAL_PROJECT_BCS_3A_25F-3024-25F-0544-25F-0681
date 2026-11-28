MARIO.COM: src/*.inc src/mario.asm
	nasm -f bin -I src/ src/mario.asm -o MARIO.COM -l build.lst
