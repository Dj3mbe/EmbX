"""Films with a text subtitle in green, a styled one in yellow, a picture one in
blue and a second text one in pink. $1: a folder to make them in."""
import os, struct, subprocess, sys

COLOR = 41, 110, 240
LENGTH = 900


def clock(seconds, mark): return f'{seconds // 3600:02}:{seconds // 60 % 60:02}:{seconds % 60:02}{mark}'


def picture_subtitle(path, width, height, top):
    w, h = width // 2, height // 12; x = (width - w) // 2; line = b''
    for color, run in ((1, w // 3), (0, w // 3), (1, w - w // 3 * 2)): line += bytes([0, (0xC0 if color else 0x40) | run >> 8, run & 255]) + (b'\1' if color else b'')
    body, data = struct.pack('>HH', w, h) + (line + b'\0\0') * h, b''
    for number, start in enumerate(range(1, LENGTH - 4, 5)):
        for shown, at in ((1, start), (0, start + 4)):
            def part(kind, inside): return b'PG' + struct.pack('>IIBH', at * 90000, 0, kind, len(inside)) + inside
            data += part(0x16, struct.pack('>HHBHBBBB', width, height, 0x10, number * 2 + 1 - shown, 0x80, 0, 0, shown) + (struct.pack('>HBBHH', 0, 0, 0, x, top) if shown else b''))
            data += part(0x17, struct.pack('>BBHHHH', 1, 0, x, top, w, h))
            if shown: data += part(0x14, bytes([0, 0, 1, *COLOR, 255])) + part(0x15, struct.pack('>HBB', 0, 0, 0xC0) + struct.pack('>I', len(body))[1:] + body)
            data += part(0x80, b'')
    with open(path, 'wb') as file: file.write(data)


STYLED = '''[Script Info]
ScriptType: v4.00+
PlayResX: 1280
PlayResY: 720

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: D,Arial,48,&H00FFFFFF,&H000000FF,&H00000000,&H80000000,0,0,0,0,100,100,0,0,1,2,2,2,10,10,30,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
'''


def films(folder):
    os.makedirs(folder, exist_ok=True); at = lambda name: os.path.join(folder, name)
    for name, text in (('one.srt', '<font color="#00ff00">Subtitle line one\nand line two</font>'), ('two.srt', '<font color="#ff00ff">Second language</font>')):
        with open(at(name), 'w') as file:
            for number, start in enumerate(range(1, LENGTH - 4, 5), 1): file.write(f"{number}\n{clock(start, ',000')} --> {clock(start + 4, ',000')}\n{text}\n\n")
    with open(at('styled.ass'), 'w') as file:
        file.write(STYLED)
        for start in range(1, LENGTH - 4, 5):
            for text in ('{\\1c&H00FFFF&}Styled line one\\Nand line two', '{\\an8}Top line', '{\\pos(300,360)\\fs30}SIGN', '{\\pos(1000,680)\\1c&HFFFF00&\\fs30}SIGN LOW'):
                file.write(f"Dialogue: 0,{clock(start, '.00')},{clock(start + 4, '.00')},D,,0,0,0,,{text}\n")
    for name, height in (('tall', 1080), ('wide', 804)):
        picture_subtitle(at(f'{name}.sup'), 1920, height, height * 17 // 20)
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', f'testsrc2=s=1920x{height}:r=24:d={LENGTH},hue=s=0,eq=brightness=-0.4:contrast=0.4', '-i', at('one.srt'), '-i', at('styled.ass'), '-i', at(f'{name}.sup'), '-i', at('two.srt'), *(part for n in range(5) for part in ('-map', str(n))), '-c:v', 'libx264', '-preset', 'ultrafast', '-crf', '40', '-c:s', 'copy', at(f'{name}.mkv')], check=True)
    return at('tall.mkv'), at('wide.mkv')


if __name__ == '__main__': films(sys.argv[1])
