import { build } from 'esbuild'
import { mkdir, readdir, rm, writeFile } from 'node:fs/promises'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..')
const functionsDir = path.join(root, 'functions')
const outDir = path.join(functionsDir, '.build')

const sdkShim = {
  name: 'insforge-sdk-shim',
  setup(build) {
    build.onResolve({ filter: /^npm:@insforge\/sdk$/ }, () => ({
      path: 'insforge-sdk',
      namespace: 'insforge-sdk-shim'
    }))
    build.onLoad({ filter: /.*/, namespace: 'insforge-sdk-shim' }, () => ({
      contents: `
        const injected = (...args) => globalThis.__insforgeInjectedClient(...args)
        export const createClient = (config) => injected(config)
        export const createAdminClient = (config) => {
          const { apiKey, ...rest } = config ?? {}
          const key = typeof apiKey === 'string' ? apiKey.trim() : ''
          if (!key) throw new Error('Missing apiKey. Pass apiKey to createAdminClient().')
          return injected({ ...rest, accessToken: key, isServerMode: true })
        }
      `,
      loader: 'js'
    }))
  }
}

const files = (await readdir(functionsDir)).filter((file) => file.endsWith('.ts'))
await mkdir(outDir, { recursive: true })

for (const file of files) {
  const slug = file.replace(/\.ts$/, '')
  const entry = path.join(outDir, `.entry-${slug}.js`)
  await writeFile(
    entry,
    `const mod = require(${JSON.stringify(path.join(functionsDir, file))})\nmodule.exports = mod.default || mod\n`
  )
  await build({
    entryPoints: [entry],
    outfile: path.join(outDir, `${slug}.js`),
    bundle: true,
    platform: 'neutral',
    format: 'cjs',
    target: 'es2022',
    banner: { js: 'globalThis.__insforgeInjectedClient = createClient;' },
    plugins: [sdkShim],
    logLevel: 'warning'
  })
  await rm(entry, { force: true })
  console.log(`built functions/.build/${slug}.js`)
}
