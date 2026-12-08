import Phaser from 'phaser';

/** Placeholder boot scene: nothing to load yet (all art is shapes), so it goes straight to the mission. */
export class Boot extends Phaser.Scene {
  constructor() {
    super('Boot');
  }

  create(): void {
    this.scene.start('Mission');
  }
}
