// Copies the generated types to the frontend/admin repos, only if their src/lib dirs exist.
import { copyFileSync, existsSync } from 'node:fs'

const src = 'types/database.types.ts'
for (const repo of ['aywait.ph-frontend', 'aywait.ph-admin']) {
  const dir = `../${repo}/src/lib`
  if (existsSync(dir)) {
    copyFileSync(src, `${dir}/database.types.ts`)
    console.log(`copied types to ${dir}`)
  } else {
    console.log(`skipped ${repo} (${dir} does not exist)`)
  }
}
