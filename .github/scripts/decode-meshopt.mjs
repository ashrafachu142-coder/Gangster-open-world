import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { dequantize, textureCompress } from '@gltf-transform/functions';
import { MeshoptDecoder } from 'meshoptimizer';
import sharp from 'sharp';

const input = process.argv[2];
const output = process.argv[3];
if (!input || !output) throw new Error('Usage: node decode-meshopt.mjs input.glb output.glb');

await MeshoptDecoder.ready;
const io = new NodeIO()
  .registerExtensions(ALL_EXTENSIONS)
  .registerDependencies({ 'meshopt.decoder': MeshoptDecoder });

const document = await io.read(input);

// Decode Meshopt and remove the unsupported compression extension from the saved asset.
for (const extension of document.getRoot().listExtensionsUsed()) {
  if (extension.extensionName === 'EXT_meshopt_compression') extension.dispose();
}

// Convert embedded WebP images to PNG so Godot does not need EXT_texture_webp.
await document.transform(
  dequantize(),
  textureCompress({ encoder: sharp, targetFormat: 'png' }),
);
for (const extension of document.getRoot().listExtensionsUsed()) {
  if (extension.extensionName === 'EXT_texture_webp') extension.dispose();
}

await io.write(output, document);
console.log('Decoded Meshopt and converted WebP textures to PNG:', output);
