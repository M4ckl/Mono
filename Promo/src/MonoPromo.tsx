import React from 'react';
import {
  AbsoluteFill,
  Audio,
  Easing,
  OffthreadVideo,
  Sequence,
  interpolate,
  staticFile,
  useCurrentFrame,
} from 'remotion';

// ── Design tokens (taken from the app: black background, white tracked caps, SF Pro) ──
const FONT = '"SF Pro Display", -apple-system, BlinkMacSystemFont, "Helvetica Neue", sans-serif';
const INK = '#FFFFFF';
const MUTED = 'rgba(235,235,245,0.6)';
const FAINT = 'rgba(235,235,245,0.32)';
// "Professional trust" motion: ~21f, no overshoot.
const EASE = Easing.bezier(0, 0, 0.2, 1);
const ENTER = 21;
const FADE = 12;

// ── Timeline: the single source of truth (frames @ 30 fps) ──
const sec = (s: number) => Math.round(s * 30);
const ENTRY_PARTS = [
  { src: 'clips/entry1.mp4', len: sec(7.3) },
  { src: 'clips/entry2.mp4', len: sec(3.7) },
  { src: 'clips/entry3.mp4', len: sec(4.0) },
];
const ENTRY_LEN = ENTRY_PARTS.reduce((a, p) => a + p.len, 0);

const lengths = {
  intro: sec(2.6),
  hero: sec(5),
  entry: ENTRY_LEN,
  trends: sec(9.5),
  blocks: sec(13),
  settings: sec(10.6),
  outro: sec(5.6),
};
type ShotName = keyof typeof lengths;
export const SHOTS = (Object.keys(lengths) as ShotName[]).reduce(
  (acc, name, i, names) => {
    const from = i === 0 ? 0 : acc[names[i - 1]].from + acc[names[i - 1]].len;
    acc[name] = { from, len: lengths[name] };
    return acc;
  },
  {} as Record<ShotName, { from: number; len: number }>,
);
export const TOTAL_FRAMES = SHOTS.outro.from + SHOTS.outro.len;

// ── SFX pin table (relative to shots) ──
const SFX: { from: number; src: string; volume: number; len?: number }[] = [
  { from: SHOTS.hero.from, src: 'audio/air-zoom-vacuum.mp3', volume: 0.35, len: sec(2) },
  { from: SHOTS.entry.from, src: 'audio/sweep-fast-small.mp3', volume: 0.3 },
  { from: SHOTS.trends.from, src: 'audio/sweep-fast-small.mp3', volume: 0.3 },
  { from: SHOTS.blocks.from, src: 'audio/sweep-fast-small.mp3', volume: 0.3 },
  { from: SHOTS.settings.from, src: 'audio/sweep-fast-small.mp3', volume: 0.3 },
  { from: SHOTS.outro.from + 6, src: 'audio/impact-deep-whoosh.mp3', volume: 0.3, len: sec(2.5) },
  { from: SHOTS.outro.from + 24, src: 'audio/shimmer-sparkle-sweep.mp3', volume: 0.22, len: sec(2.5) },
];

// ── Helpers ──
const rise = (frame: number, delay = 0, distance = 16) => {
  const p = interpolate(frame - delay, [0, ENTER], [0, 1], {
    easing: EASE,
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });
  return { opacity: p, transform: `translateY(${(1 - p) * distance}px)` };
};

/** Fades a whole shot in and out so every cut passes through black. */
const ShotFade: React.FC<{ len: number; children: React.ReactNode }> = ({ len, children }) => {
  const frame = useCurrentFrame();
  const opacity = interpolate(frame, [0, FADE, len - FADE, len], [0, 1, 1, 0], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });
  return <AbsoluteFill style={{ opacity }}>{children}</AbsoluteFill>;
};

// ── iPhone frame around a screen recording ──
const SCREEN_W = 720;
const SCREEN_H = 1564;
const Phone: React.FC<{ height: number; children: React.ReactNode }> = ({ height, children }) => {
  const scale = height / SCREEN_H;
  const w = SCREEN_W * scale;
  const bezel = 13;
  const radius = 58;
  return (
    <div
      style={{
        position: 'relative',
        width: w + bezel * 2,
        height: height + bezel * 2,
        borderRadius: radius + bezel,
        padding: bezel,
        background: 'linear-gradient(145deg, #4a4a4e 0%, #1d1d1f 35%, #2c2c2e 70%, #48484a 100%)',
        boxShadow: '0 40px 120px rgba(0,0,0,0.9), 0 0 0 1px rgba(255,255,255,0.08) inset',
      }}
    >
      <div
        style={{
          position: 'relative',
          width: w,
          height,
          borderRadius: radius,
          overflow: 'hidden',
          background: '#000',
          boxShadow: '0 0 0 3px #050505',
        }}
      >
        {children}
        {/* Dynamic Island */}
        <div
          style={{
            position: 'absolute',
            top: height * 0.0125,
            left: '50%',
            width: w * 0.29,
            height: height * 0.04,
            transform: 'translateX(-50%)',
            borderRadius: 999,
            background: '#000',
          }}
        />
      </div>
    </div>
  );
};

const Clip: React.FC<{ src: string }> = ({ src }) => (
  <OffthreadVideo src={staticFile(src)} muted style={{ width: '100%', height: '100%', objectFit: 'cover' }} />
);

// ── Feature scene: phone on one side, copy on the other ──
const Feature: React.FC<{
  len: number;
  side: 'left' | 'right';
  kicker: string;
  title: string[];
  body: string;
  steps?: { at: number; text: string }[];
  children: React.ReactNode;
}> = ({ len, side, kicker, title, body, steps, children }) => {
  const frame = useCurrentFrame();
  const enter = interpolate(frame, [0, ENTER + 6], [0, 1], {
    easing: EASE,
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
  });
  // A slow drift keeps the phone alive during long static app moments.
  const drift = interpolate(frame, [0, len], [0, -14]);
  const dir = side === 'left' ? -1 : 1;
  const phone = (
    <div
      style={{
        opacity: enter,
        transform: `translateX(${(1 - enter) * 60 * dir}px) translateY(${drift}px)`,
      }}
    >
      <Phone height={900}>{children}</Phone>
    </div>
  );
  const activeStep = steps ? steps.filter((s) => frame >= s.at).length - 1 : -1;
  const copy = (
    <div style={{ width: 640, display: 'flex', flexDirection: 'column', gap: 28 }}>
      <div style={{ ...rise(frame, 4), fontSize: 22, fontWeight: 700, letterSpacing: 5, color: FAINT }}>{kicker}</div>
      <div style={{ display: 'flex', flexDirection: 'column' }}>
        {title.map((line, i) => (
          <div
            key={line}
            style={{
              ...rise(frame, 9 + i * 5, 24),
              fontSize: 96,
              lineHeight: 1.0,
              fontWeight: 900,
              letterSpacing: 1,
              color: INK,
            }}
          >
            {line}
          </div>
        ))}
      </div>
      <div style={{ ...rise(frame, 22), fontSize: 30, lineHeight: 1.4, fontWeight: 500, color: MUTED, maxWidth: 600 }}>
        {body}
      </div>
      {steps && (
        <div style={{ ...rise(frame, 30), display: 'flex', flexDirection: 'column', gap: 14, marginTop: 12 }}>
          {steps.map((s, i) => {
            const on = i === activeStep;
            const done = i < activeStep;
            const p = interpolate(frame - s.at, [0, 10], [0, 1], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp' });
            return (
              <div key={s.text} style={{ display: 'flex', alignItems: 'center', gap: 18 }}>
                <div
                  style={{
                    width: 40,
                    height: 40,
                    borderRadius: 20,
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    fontSize: 18,
                    fontWeight: 800,
                    background: on ? INK : 'rgba(255,255,255,0.08)',
                    color: on ? '#000' : done ? INK : FAINT,
                    transform: `scale(${on ? 1 + 0.06 * (1 - p) : 1})`,
                  }}
                >
                  {i + 1}
                </div>
                <div
                  style={{
                    fontSize: 28,
                    fontWeight: 700,
                    letterSpacing: 2,
                    color: on ? INK : done ? MUTED : FAINT,
                  }}
                >
                  {s.text}
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
  return (
    <ShotFade len={len}>
      <AbsoluteFill style={{ background: '#000', fontFamily: FONT }}>
        <Glow x={side === 'left' ? 32 : 68} />
        <AbsoluteFill
          style={{
            flexDirection: side === 'left' ? 'row' : 'row-reverse',
            alignItems: 'center',
            justifyContent: 'center',
            gap: 160,
          }}
        >
          {phone}
          {copy}
        </AbsoluteFill>
      </AbsoluteFill>
    </ShotFade>
  );
};

const Glow: React.FC<{ x: number }> = ({ x }) => (
  <AbsoluteFill
    style={{ background: `radial-gradient(circle at ${x}% 50%, rgba(255,255,255,0.07) 0%, rgba(0,0,0,0) 38%)` }}
  />
);

// ── Opening wordmark ──
const Wordmark: React.FC<{ size: number; delay?: number }> = ({ size, delay = 0 }) => {
  const frame = useCurrentFrame();
  return (
    <div style={{ display: 'flex', gap: size * 0.08 }}>
      {'MONO'.split('').map((ch, i) => {
        const p = interpolate(frame - delay - i * 4, [0, ENTER], [0, 1], {
          easing: EASE,
          extrapolateLeft: 'clamp',
          extrapolateRight: 'clamp',
        });
        return (
          <span
            key={i}
            style={{
              fontSize: size,
              fontWeight: 900,
              color: INK,
              opacity: p,
              transform: `translateY(${(1 - p) * size * 0.18}px)`,
              display: 'inline-block',
              letterSpacing: size * 0.06,
            }}
          >
            {ch}
          </span>
        );
      })}
    </div>
  );
};

const Intro: React.FC = () => {
  const frame = useCurrentFrame();
  return (
    <ShotFade len={SHOTS.intro.len}>
      <AbsoluteFill style={{ background: '#000', fontFamily: FONT, alignItems: 'center', justifyContent: 'center', gap: 26 }}>
        <Wordmark size={170} delay={4} />
        <div style={{ ...rise(frame, 26), fontSize: 30, fontWeight: 600, letterSpacing: 8, color: MUTED }}>
          EXPENSE TRACKING. NOTHING ELSE.
        </div>
      </AbsoluteFill>
    </ShotFade>
  );
};

const Hero: React.FC = () => (
  <ShotFade len={SHOTS.hero.len}>
    <AbsoluteFill style={{ background: '#000' }}>
      <OffthreadVideo src={staticFile('clips/hero.mp4')} muted />
    </AbsoluteFill>
  </ShotFade>
);

const Outro: React.FC = () => {
  const frame = useCurrentFrame();
  const enter = interpolate(frame, [0, ENTER + 6], [0, 1], { easing: EASE, extrapolateLeft: 'clamp', extrapolateRight: 'clamp' });
  return (
    <ShotFade len={SHOTS.outro.len}>
      <AbsoluteFill style={{ background: '#000', fontFamily: FONT }}>
        <Glow x={68} />
        <AbsoluteFill style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 160 }}>
          <div style={{ width: 640, display: 'flex', flexDirection: 'column', gap: 30 }}>
            <Wordmark size={150} delay={6} />
            <div style={{ ...rise(frame, 26), fontSize: 34, lineHeight: 1.4, fontWeight: 600, color: INK }}>
              Track your spending in one swipe.
            </div>
            <div style={{ ...rise(frame, 34), fontSize: 26, fontWeight: 700, letterSpacing: 4, color: FAINT }}>
              LOCAL-FIRST · NO ACCOUNT · NO ADS
            </div>
            <div style={{ ...rise(frame, 42), fontSize: 24, fontWeight: 600, letterSpacing: 3, color: MUTED }}>
              FOR IPHONE
            </div>
          </div>
          <div style={{ opacity: enter, transform: `translateX(${(1 - enter) * 60}px)` }}>
            <Phone height={900}>
              <Clip src="clips/onboarding.mp4" />
            </Phone>
          </div>
        </AbsoluteFill>
      </AbsoluteFill>
    </ShotFade>
  );
};

// Entry sub-clips play back to back inside one phone.
const EntryClips: React.FC = () => {
  let start = 0;
  return (
    <>
      {ENTRY_PARTS.map((p) => {
        const from = start;
        start += p.len;
        return (
          <Sequence key={p.src} from={from} durationInFrames={p.len} layout="none">
            <AbsoluteFill>
              <Clip src={p.src} />
            </AbsoluteFill>
          </Sequence>
        );
      })}
    </>
  );
};

export const MonoPromo: React.FC<{ bgm: boolean }> = ({ bgm }) => (
  <AbsoluteFill style={{ background: '#000' }}>
    <Sequence from={SHOTS.intro.from} durationInFrames={SHOTS.intro.len}>
      <Intro />
    </Sequence>
    <Sequence from={SHOTS.hero.from} durationInFrames={SHOTS.hero.len}>
      <Hero />
    </Sequence>
    <Sequence from={SHOTS.entry.from} durationInFrames={SHOTS.entry.len}>
      <Feature
        len={SHOTS.entry.len}
        side="left"
        kicker="01 — ADD"
        title={['ONE SWIPE.', 'DONE.']}
        body="Log an expense in seconds, in any of your main currencies."
        steps={[
          { at: 0, text: 'NAME IT' },
          { at: sec(4.9), text: 'ENTER THE AMOUNT' },
          { at: ENTRY_PARTS[0].len, text: 'PICK A BLOCK' },
          { at: ENTRY_PARTS[0].len + ENTRY_PARTS[1].len, text: 'SWIPE TO ADD' },
        ]}
      >
        <EntryClips />
      </Feature>
    </Sequence>
    <Sequence from={SHOTS.trends.from} durationInFrames={SHOTS.trends.len}>
      <Feature
        len={SHOTS.trends.len}
        side="right"
        kicker="02 — TRENDS"
        title={['SEE WHERE', 'IT GOES.']}
        body="Monthly totals for every block, a daily spending chart, and an automatic split into needs, wants and extras."
      >
        <Clip src="clips/trends.mp4" />
      </Feature>
    </Sequence>
    <Sequence from={SHOTS.blocks.from} durationInFrames={SHOTS.blocks.len}>
      <Feature
        len={SHOTS.blocks.len}
        side="left"
        kicker="03 — BLOCKS"
        title={['ORGANIZE', 'BY BLOCKS.']}
        body="Groceries, coffee, travel. Each block has its own currency, today's total and a full transaction history."
      >
        <Clip src="clips/blocks.mp4" />
      </Feature>
    </Sequence>
    <Sequence from={SHOTS.settings.from} durationInFrames={SHOTS.settings.len}>
      <Feature
        len={SHOTS.settings.len}
        side="right"
        kicker="04 — SETTINGS"
        title={['MAKE IT', 'YOURS.']}
        body="Up to five main currencies with your own rates, a Home Screen widget, iCloud backup and eight languages."
      >
        <Clip src="clips/settings.mp4" />
      </Feature>
    </Sequence>
    <Sequence from={SHOTS.outro.from} durationInFrames={SHOTS.outro.len}>
      <Outro />
    </Sequence>

    {bgm && (
      <Audio
        src={staticFile('audio/house-vibez.mp3')}
        volume={(f) =>
          interpolate(f, [0, 30, TOTAL_FRAMES - 75, TOTAL_FRAMES], [0, 0.34, 0.34, 0], {
            extrapolateLeft: 'clamp',
            extrapolateRight: 'clamp',
          })
        }
      />
    )}
    {SFX.map((s, i) => (
      <Sequence key={i} from={s.from} durationInFrames={s.len ?? sec(1.5)}>
        <Audio src={staticFile(s.src)} volume={s.volume} />
      </Sequence>
    ))}
  </AbsoluteFill>
);
