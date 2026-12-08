import Phaser from 'phaser';
import { BACKGROUND, VIEW_H, VIEW_W } from './config';
import { Bench } from './scenes/Bench';
import { Boot } from './scenes/Boot';
import { End } from './scenes/End';
import { Game } from './scenes/Game';

const game = new Phaser.Game({
  type: Phaser.AUTO,
  parent: 'game',
  width: VIEW_W,
  height: VIEW_H,
  backgroundColor: BACKGROUND,
  render: { mipmapFilter: 'LINEAR_MIPMAP_LINEAR' }, // zombie parts are drawn far smaller than their art
  scale: { mode: Phaser.Scale.FIT, autoCenter: Phaser.Scale.CENTER_BOTH },
  disableContextMenu: true, // right-click is a game command
  audio: { noAudio: true }, // no sound in Phase 1
  scene: [Boot, Game, End, Bench],
});

const params = new URLSearchParams(window.location.search);
if (params.has('debug') || params.has('bench')) window.lp = { game };
