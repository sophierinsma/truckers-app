import { ReactNode, useRef } from 'react';
import Svg, {
  Circle,
  ClipPath,
  Defs,
  Ellipse,
  G,
  LinearGradient,
  Path,
  RadialGradient,
  Rect,
  Stop,
} from 'react-native-svg';
import {
  AvatarLook,
  CLOTHES_COLORS,
  EYE_COLORS,
  HAIR_COLORS,
  HairStyle,
  SKIN_TONES,
} from '../avatar/avatarLook';
import { shade } from '../color';

// Your character: a face with shoulders, drawn from shapes, in a 200 x 200 box.
// The parts are drawn back to front: shirt, hair at the back, neck, ears, face,
// beard, mouth, nose, eyes, eyebrows, hair at the front, glasses, hat.

// Which part to show: the whole picture, or zoomed in (for the small option tiles).
export type AvatarCrop = 'full' | 'portrait' | 'head' | 'eyes' | 'chin';
const CROPS: Record<AvatarCrop, string> = {
  full: '0 0 200 200',
  portrait: '14 8 172 172',
  head: '34 16 132 132',
  eyes: '58 62 84 84',
  chin: '56 92 88 88',
};

type Props = {
  look: AvatarLook;
  size: number;
  crop?: AvatarCrop;
};

// Each avatar on screen gets its own names for its gradients and clip shapes.
let nextId = 0;

export default function Avatar({ look, size, crop = 'full' }: Props) {
  const id = useRef(`a${nextId++}`).current;
  const skin = SKIN_TONES[look.skin] ?? SKIN_TONES[0];
  const hair = HAIR_COLORS[look.hairColor] ?? HAIR_COLORS[0];
  const eye = EYE_COLORS[look.eyeColor] ?? EYE_COLORS[0];
  const clothes = CLOTHES_COLORS[look.clothesColor] ?? CLOTHES_COLORS[0];
  const brow = shade(hair, -0.25);
  // Lines on the face (eyelids, nose): a dark version of the skin.
  const line = shade(skin, -0.55);
  const url = (name: string) => `url(#${id}${name})`;
  const hatOn = look.headwear !== 'none';

  return (
    <Svg width={size} height={size} viewBox={CROPS[crop]}>
      <Defs>
        {/* Light from the top left: a bit lighter in the middle, darker at the edges. */}
        <RadialGradient id={`${id}face`} cx="44%" cy="38%" r="65%">
          <Stop offset="0" stopColor={shade(skin, 0.14)} />
          <Stop offset="0.65" stopColor={skin} />
          <Stop offset="1" stopColor={shade(skin, -0.16)} />
        </RadialGradient>
        <LinearGradient id={`${id}hair`} x1="0" y1="0" x2="0.3" y2="1">
          <Stop offset="0" stopColor={shade(hair, 0.2)} />
          <Stop offset="1" stopColor={shade(hair, -0.15)} />
        </LinearGradient>
        <LinearGradient id={`${id}shirt`} x1="0" y1="0" x2="0" y2="1">
          <Stop offset="0" stopColor={shade(clothes, 0.12)} />
          <Stop offset="1" stopColor={shade(clothes, -0.25)} />
        </LinearGradient>
        <RadialGradient id={`${id}iris`} cx="45%" cy="40%" r="60%">
          <Stop offset="0" stopColor={shade(eye, 0.35)} />
          <Stop offset="1" stopColor={shade(eye, -0.3)} />
        </RadialGradient>
        <LinearGradient id={`${id}lens`} x1="0" y1="0" x2="0" y2="1">
          <Stop offset="0" stopColor="#1b2433" />
          <Stop offset="1" stopColor="#3d5068" />
        </LinearGradient>
        {/* The eye whites: the iris is cut off at their edges. */}
        <ClipPath id={`${id}eyes`}>
          <Ellipse cx={81} cy={100} rx={9.5} ry={8} />
          <Ellipse cx={119} cy={100} rx={9.5} ry={8} />
        </ClipPath>
        {/* With a hat on, the hair only shows below its edge. */}
        <ClipPath id={`${id}underHat`}>
          <Rect x={0} y={86} width={200} height={114} />
        </ClipPath>
      </Defs>

      {/* Shirt and shoulders, with a round collar */}
      <Path
        d="M26 200 C28 174 50 160 85 155 Q100 170 115 155 C150 160 172 174 174 200 Z"
        fill={url('shirt')}
      />
      <Path
        d="M85 155 Q100 172 115 155"
        stroke={shade(clothes, -0.3)}
        strokeWidth={4}
        fill="none"
        strokeLinecap="round"
      />

      {/* Hair at the back (long hair, the bun, the afro...) */}
      <G clipPath={hatOn ? url('underHat') : undefined} fill={url('hair')}>
        {hairBack(look.hair)}
      </G>

      {/* Neck, a bit darker in the shadow of the head */}
      <Path d="M86 128 L86 160 Q100 168 114 160 L114 128 Z" fill={shade(skin, -0.14)} />

      {/* Ears */}
      <Ellipse cx={57} cy={102} rx={8} ry={12} fill={shade(skin, -0.06)} />
      <Ellipse cx={143} cy={102} rx={8} ry={12} fill={shade(skin, -0.06)} />
      <Ellipse cx={58} cy={103} rx={4} ry={7} fill={shade(skin, -0.2)} />
      <Ellipse cx={142} cy={103} rx={4} ry={7} fill={shade(skin, -0.2)} />

      {/* Face */}
      <Path d={HEAD} fill={url('face')} />
      {/* Rosy cheeks */}
      <Ellipse cx={73} cy={117} rx={8} ry={5} fill="#ff6b6b" opacity={0.16} />
      <Ellipse cx={127} cy={117} rx={8} ry={5} fill="#ff6b6b" opacity={0.16} />

      {/* Beard and mustache */}
      <G fill={hair}>{facialHair(look.facialHair)}</G>

      {/* A friendly smile */}
      <Path d="M88 124 Q100 136 112 124 Q100 128.5 88 124 Z" fill="#7d2b2b" />
      <Path d="M92 126.2 Q100 129 108 126.2 L107 127.6 Q100 129.8 93 127.6 Z" fill="#ffffff" />

      {/* Nose */}
      <Path
        d="M101 101 Q105 111 102.5 114.5 Q99.5 116.5 96 114.5"
        stroke={line}
        strokeOpacity={0.45}
        strokeWidth={2.2}
        fill="none"
        strokeLinecap="round"
      />

      {/* Eyes: white, a colored iris with a dark pupil and a highlight, and an eyelid line */}
      <Ellipse cx={81} cy={100} rx={9.5} ry={8} fill="#ffffff" />
      <Ellipse cx={119} cy={100} rx={9.5} ry={8} fill="#ffffff" />
      <G clipPath={url('eyes')}>
        {[81, 119].map((x) => (
          <G key={x}>
            <Circle cx={x} cy={101} r={6.2} fill={url('iris')} />
            <Circle cx={x} cy={101} r={2.8} fill="#141414" />
            <Circle cx={x + 2.2} cy={98.6} r={1.8} fill="#ffffff" />
          </G>
        ))}
      </G>
      {[81, 119].map((x) => (
        <Path
          key={x}
          d={`M${x - 10} 98.5 Q${x} 89.5 ${x + 10} 98.5`}
          stroke={line}
          strokeOpacity={0.8}
          strokeWidth={1.8}
          fill="none"
          strokeLinecap="round"
        />
      ))}

      {/* Eyebrows */}
      {eyebrows(look.eyebrows, brow)}

      {/* Hair at the front */}
      <G clipPath={hatOn ? url('underHat') : undefined} fill={url('hair')}>
        {hairFront(look.hair)}
      </G>
      {!hatOn && hasHairOnTop(look.hair) && (
        // A shine on the hair.
        <Path
          d="M80 52 Q100 43 120 52"
          stroke="#ffffff"
          strokeOpacity={0.18}
          strokeWidth={4}
          fill="none"
          strokeLinecap="round"
        />
      )}
      {look.hair === 'none' && !hatOn && (
        // A shine on a bald head.
        <Ellipse cx={88} cy={60} rx={14} ry={7} fill="#ffffff" opacity={0.18} />
      )}

      {/* Glasses */}
      {glasses(look.glasses, url('lens'))}

      {/* Hat */}
      {headwear(look.headwear, clothes)}
    </Svg>
  );
}

// The outline of the face: round at the top, a soft chin at the bottom.
const HEAD = 'M100 146 C78 146 60 130 57 104 C54 74 70 46 100 46 C130 46 146 74 143 104 C140 130 122 146 100 146 Z';

function hasHairOnTop(style: HairStyle) {
  return style !== 'none' && style !== 'buzz' && style !== 'curly' && style !== 'afro';
}

function hairBack(style: HairStyle): ReactNode {
  switch (style) {
    case 'long':
      return (
        <Path d="M50 100 C46 60 70 38 100 38 C130 38 154 60 150 100 L155 176 Q132 186 118 170 L116 126 L84 126 L82 170 Q68 186 45 176 Z" />
      );
    case 'bob':
      return (
        <Path d="M51 100 C47 62 72 40 100 40 C128 40 153 62 149 100 L151 138 Q141 146 131 139 L130 118 L70 118 L69 139 Q59 146 49 138 Z" />
      );
    case 'bun':
      return <Circle cx={100} cy={34} r={17} />;
    case 'ponytail':
      return (
        <Path d="M128 60 C162 66 166 112 152 146 C149 122 142 98 126 80 Z" />
      );
    case 'afro':
      return <Circle cx={100} cy={78} r={58} />;
    default:
      return null;
  }
}

function hairFront(style: HairStyle): ReactNode {
  switch (style) {
    case 'buzz':
      return (
        <Path
          opacity={0.85}
          d="M58 97 C56 62 76 44 100 44 C124 44 144 62 142 97 C140 84 136 75 131 69 C114 64 86 64 69 69 C64 75 60 84 58 97 Z"
        />
      );
    case 'short':
      return (
        <Path d="M56 100 C52 60 74 38 102 38 C130 38 150 58 144 100 C142 86 138 77 132 70 C116 74 90 72 70 63 C64 73 59 86 56 100 Z" />
      );
    case 'quiff':
      return (
        <Path d="M56 100 C50 62 70 34 104 29 C124 27 141 35 146 52 C150 67 146 85 144 100 C141 85 137 75 131 67 C113 70 94 66 79 55 C70 66 62 80 56 100 Z" />
      );
    case 'curly':
      return (
        <>
          <Path d="M57 98 C55 64 74 44 100 44 C126 44 145 64 143 98 C140 84 136 76 130 70 C112 66 88 66 70 70 C64 76 60 84 57 98 Z" />
          {CURLS.map(([x, y], i) => (
            <Circle key={i} cx={x} cy={y} r={12} />
          ))}
        </>
      );
    case 'afro':
      return (
        <Path d="M58 98 C56 70 70 52 100 50 C130 52 144 70 142 98 C138 84 132 77 124 73 C108 70 92 70 76 73 C68 77 62 84 58 98 Z" />
      );
    case 'bob':
      return (
        <Path d="M57 104 C53 62 74 41 100 41 C126 41 147 62 143 104 C141 90 139 81 135 74 C114 80 86 80 65 74 C61 81 59 90 57 104 Z" />
      );
    case 'long':
      return (
        <Path d="M55 108 C51 62 74 39 100 39 C126 39 149 62 145 108 C143 94 141 81 135 71 C122 65 108 59 100 52 C92 59 78 65 65 71 C59 81 57 94 55 108 Z" />
      );
    case 'bun':
    case 'ponytail':
      // Pulled back tight.
      return (
        <Path d="M57 98 C55 62 76 43 100 43 C124 43 145 62 143 98 C141 85 137 76 132 70 C114 62 86 62 68 70 C63 76 59 85 57 98 Z" />
      );
    default:
      return null;
  }
}

// Where the curls go around the top of the head.
const CURLS: [number, number][] = [
  [61, 86],
  [62, 70],
  [71, 56],
  [85, 47],
  [101, 44],
  [117, 47],
  [130, 56],
  [138, 70],
  [139, 86],
];

function facialHair(style: AvatarLook['facialHair']): ReactNode {
  const mustache = (
    <Path d="M85 122 Q92 114.5 100 119 Q108 114.5 115 122 Q108 120.5 100 123.5 Q92 120.5 85 122 Z" />
  );
  switch (style) {
    case 'stubble':
      return (
        <G opacity={0.28}>
          <Path d="M60 106 C62 132 80 146 100 146 C120 146 138 132 140 106 C134 123 120 129 100 129 C80 129 66 123 60 106 Z" />
          <Path d="M86 121 Q100 115 114 121 Q100 119 86 121 Z" />
        </G>
      );
    case 'mustache':
      return mustache;
    case 'goatee':
      return (
        <>
          {mustache}
          <Path d="M91 131 Q100 134.5 109 131 Q108 143 100 145 Q92 143 91 131 Z" />
        </>
      );
    case 'beard':
      return (
        <>
          <Path d="M57 98 C57 134 77 154 100 154 C123 154 143 134 143 98 L137 100 C135 117 127 128 113 129 Q100 124.5 87 129 C73 128 65 117 63 100 Z" />
          {mustache}
        </>
      );
    default:
      return null;
  }
}

function eyebrows(style: AvatarLook['eyebrows'], color: string): ReactNode {
  const width = { natural: 3.6, thin: 2.2, thick: 5.6, arched: 3.6 }[style];
  const left = style === 'arched' ? 'M70 90 Q77 79 92 85' : 'M70 89 Q81 82 92 86';
  const right = style === 'arched' ? 'M108 85 Q123 79 130 90' : 'M108 86 Q119 82 130 89';
  return [left, right].map((d) => (
    <Path key={d} d={d} stroke={color} strokeWidth={width} fill="none" strokeLinecap="round" />
  ));
}

function glasses(style: AvatarLook['glasses'], lens: string): ReactNode {
  const frame = '#20242c';
  switch (style) {
    case 'round':
      return (
        <G stroke={frame} strokeWidth={3} fill="none">
          <Circle cx={81} cy={100} r={13} fill="#ffffff" fillOpacity={0.08} />
          <Circle cx={119} cy={100} r={13} fill="#ffffff" fillOpacity={0.08} />
          <Path d="M94 98 Q100 94 106 98 M68 98 L58 96 M132 98 L142 96" />
        </G>
      );
    case 'square':
      return (
        <G stroke={frame} strokeWidth={3.2} fill="none">
          <Rect x={66} y={90} width={30} height={20} rx={4} fill="#ffffff" fillOpacity={0.08} />
          <Rect x={104} y={90} width={30} height={20} rx={4} fill="#ffffff" fillOpacity={0.08} />
          <Path d="M96 97 Q100 94 104 97 M66 96 L58 95 M134 96 L142 95" />
        </G>
      );
    case 'aviators':
      return (
        <G stroke="#c9a24a" strokeWidth={2.2}>
          <Path d="M67 91 L95 91 Q97 104 89 111 Q80 116 72 110 Q65 103 67 91 Z" fill={lens} />
          <Path d="M105 91 L133 91 Q135 103 128 110 Q120 116 111 111 Q103 104 105 91 Z" fill={lens} />
          <Path d="M95 92 Q100 89 105 92 M67 92 L58 94 M133 92 L142 94" fill="none" />
          {/* Light reflecting in the lenses */}
          <Path d="M72 95 L80 95 L74 103 Z M110 95 L118 95 L112 103 Z" fill="#ffffff" fillOpacity={0.25} stroke="none" />
        </G>
      );
    default:
      return null;
  }
}

function headwear(style: AvatarLook['headwear'], color: string): ReactNode {
  switch (style) {
    case 'cap':
      // A trucker cap: a light front panel with a badge, mesh at the sides, and a brim.
      return (
        <>
          <Path d="M53 86 C53 52 75 33 100 33 C125 33 147 52 147 86 Z" fill={shade(color, -0.2)} />
          <Path d="M70 86 C70 52 84 36 100 36 C116 36 130 52 130 86 Z" fill="#f2f4f7" />
          <Circle cx={100} cy={62} r={10} fill={color} />
          <Path d="M94 64 L99 58 L106 58 L106 66 L94 66 Z" fill="#f2f4f7" opacity={0.9} />
          <Path d="M49 86 Q100 74 151 86 Q154 96 141 97 Q100 89 59 97 Q46 96 49 86 Z" fill={color} />
          <Path d="M52 88 Q100 78 148 88" stroke={shade(color, 0.3)} strokeWidth={1.5} fill="none" />
        </>
      );
    case 'beanie':
      return (
        <>
          <Path d="M55 86 C52 50 74 31 100 31 C126 31 148 50 145 86 Z" fill={color} />
          {/* Ribs */}
          <G stroke={shade(color, -0.18)} strokeWidth={2}>
            <Path d="M80 78 L82 42 M100 78 L100 34 M120 78 L118 42" />
          </G>
          <Path d="M52 76 Q100 67 148 76 L148 92 Q100 84 52 92 Z" fill={shade(color, -0.15)} />
          <Circle cx={100} cy={29} r={9} fill={shade(color, 0.15)} />
        </>
      );
    default:
      return null;
  }
}
