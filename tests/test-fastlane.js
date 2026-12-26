// Validador de metadatos Fastlane para IzzyOnDroid / F-Droid
// Ejecución: node tests/test-fastlane.js
'use strict';

const assert = require('assert');
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const BASE = path.join(ROOT, 'fastlane', 'metadata', 'android');
const PNG_SIG = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);

function pngDims(file) {
  const buf = fs.readFileSync(file);
  assert.ok(buf.length >= 24, file + ': PNG demasiado pequeño');
  assert.ok(buf.subarray(0, 8).equals(PNG_SIG), file + ': firma PNG inválida');
  return { w: buf.readUInt32BE(16), h: buf.readUInt32BE(20) };
}

function checkLocale(loc) {
  const dir = path.join(BASE, loc);
  assert.ok(fs.existsSync(dir), 'Falta carpeta Fastlane: ' + loc);

  const title = fs.readFileSync(path.join(dir, 'title.txt'), 'utf8').trim();
  assert.ok(title.length > 0 && title.length <= 30, loc + '/title.txt debe tener 1..30 caracteres');
  assert.ok(!/[\r\n]/.test(title), loc + '/title.txt debe ser de una sola línea');

  const shortDesc = fs.readFileSync(path.join(dir, 'short_description.txt'), 'utf8').trim();
  assert.ok(shortDesc.length > 0 && shortDesc.length <= 80, loc + '/short_description.txt excede 80 caracteres (' + shortDesc.length + ')');
  assert.ok(!/[\r\n]/.test(shortDesc), loc + '/short_description.txt debe ser de una sola línea');

  const fullDesc = fs.readFileSync(path.join(dir, 'full_description.txt'), 'utf8').trim();
  assert.ok(fullDesc.length >= 50 && fullDesc.length <= 4000, loc + '/full_description.txt fuera de rango (50..4000)');

  const clDir = path.join(dir, 'changelogs');
  assert.ok(fs.existsSync(path.join(clDir, 'default.txt')), loc + '/changelogs/default.txt es obligatorio');
  fs.readdirSync(clDir).filter(f => f.endsWith('.txt')).forEach(f => {
    const txt = fs.readFileSync(path.join(clDir, f), 'utf8').trim();
    assert.ok(txt.length > 0 && txt.length <= 500, loc + '/changelogs/' + f + ' excede 500 caracteres (' + txt.length + ')');
  });

  const icon = pngDims(path.join(dir, 'images', 'icon.png'));
  assert.strictEqual(icon.w, 512, loc + '/images/icon.png ancho debe ser 512');
  assert.strictEqual(icon.h, 512, loc + '/images/icon.png alto debe ser 512');

  const fg = pngDims(path.join(dir, 'images', 'featureGraphic.png'));
  assert.strictEqual(fg.w, 1024, loc + '/images/featureGraphic.png ancho debe ser 1024');
  assert.strictEqual(fg.h, 500, loc + '/images/featureGraphic.png alto debe ser 500');

  // Validar capturas en images/phoneScreenshots/ (máximo 8, formato PNG o JPG) y sin capturas sueltas en images/
  const imgDir = path.join(dir, 'images');
  const stray = fs.readdirSync(imgDir).filter(f => /\.(png|jpe?g|webp)$/i.test(f) && f !== 'icon.png' && f !== 'featureGraphic.png');
  assert.strictEqual(stray.length, 0, loc + '/images/ tiene imágenes sueltas fuera de phoneScreenshots/: ' + stray.join(', '));
  const shotsDir = path.join(imgDir, 'phoneScreenshots');
  if (fs.existsSync(shotsDir)) {
    const shots = fs.readdirSync(shotsDir).filter(f => /\.(png|jpe?g)$/i.test(f));
    assert.ok(shots.length <= 8, loc + '/images/phoneScreenshots excede el máximo de 8 capturas (' + shots.length + ')');
  }
}

checkLocale('en-US');
checkLocale('es-ES');

// Verificar que el script de Gradle de Flutter desactiva dependenciesInfo (limpieza de SigningBlock)
const patchFlutterPy = fs.readFileSync(path.join(ROOT, 'scripts', 'patch_flutter_android.py'), 'utf8');
assert.ok(patchFlutterPy.includes('dependenciesInfo') && patchFlutterPy.includes('includeInApk = false'),
  'scripts/patch_flutter_android.py debe desactivar dependenciesInfo.includeInApk');

console.log('Pruebas de Fastlane (IzzyOnDroid/F-Droid) OK');
