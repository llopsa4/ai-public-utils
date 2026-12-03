import Phaser from 'phaser';

/** First scene: nothing to load yet (all art is code-drawn), so it hands straight over to Game (or Bench with `?bench`). */
export class Boot extends Phaser.Scene {
  constructor() {
    super('Boot');
  }

  create(): void {
    this.scene.start(new URLSearchParams(window.location.search).has('bench') ? 'Bench' : 'Game');
  }
}
