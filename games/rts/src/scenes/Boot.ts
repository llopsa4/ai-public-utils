import Phaser from 'phaser';
import { loadArt, prepareArt } from '../render/art';

/** First scene: loads the images listed in `art/manifest.json`, then hands over to Game (or Bench with `?bench`). */
export class Boot extends Phaser.Scene {
  constructor() {
    super('Boot');
  }

  preload(): void {
    loadArt(this);
  }

  create(): void {
    prepareArt(this);
    this.scene.start(new URLSearchParams(window.location.search).has('bench') ? 'Bench' : 'Game');
  }
}
