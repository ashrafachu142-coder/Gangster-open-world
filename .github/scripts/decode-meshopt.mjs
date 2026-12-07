import { NodeIO } from '@gltf-transform/core';
import { EXTMeshoptCompression } from '@gltf-transform/extensions';
import { MeshoptDecoder } from 'meshoptimizer';

const input = process.argv[2];
const output = process.argv[3];
if (!input || !output) throw new Error('Usage: node decode-meshopt.mjs input.glb output.glb');

await MeshoptDecoder.ready;
const io = new NodeIO()
  .registerExtensions([EXTMeshoptCompression])
  .registerDependencies({ 'meshopt.decoder': MeshoptDecoder });

const document = await io.read(input);
for (const extension of document.getRoot().listExtensionsUsed()) {
  if (extension.extensionName === 'EXT_meshopt_compression') extension.dispose();
}
await io.write(output, document);
console.log('Decoded Meshopt geometry and wrote Godot-compatible GLB:', output);
