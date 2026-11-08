import React from 'react';
import { Composition } from 'remotion';
import { MonoPromo, TOTAL_FRAMES } from './MonoPromo';

export const Root: React.FC = () => (
  <Composition
    id="MonoPromo"
    component={MonoPromo}
    durationInFrames={TOTAL_FRAMES}
    fps={30}
    width={1920}
    height={1080}
    defaultProps={{ bgm: true }}
  />
);
