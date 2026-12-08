import Phaser from 'phaser';
import { CANVAS_H, CANVAS_W } from './render/board';
import { Boot } from './scenes/Boot';
import { Hud } from './scenes/Hud';
import { Mission } from './scenes/Mission';

new Phaser.Game({
  type: Phaser.AUTO,
  parent: 'game',
  width: CANVAS_W,
  height: CANVAS_H,
  backgroundColor: '#14171a',
  scale: { mode: Phaser.Scale.FIT, autoCenter: Phaser.Scale.CENTER_BOTH },
  disableContextMenu: true,
  audio: { noAudio: true },
  scene: [Boot, Mission, Hud],
});
