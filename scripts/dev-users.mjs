// Creates local dev users and report fixtures. Idempotent. Local stack only.
import { execFileSync } from 'node:child_process'
import { createClient } from '@supabase/supabase-js'

try {
  process.loadEnvFile('.env')
} catch {
  // .env is optional; DEV_USER_PASSWORD may come from the environment
}

const password = process.env.DEV_USER_PASSWORD
if (!password) {
  console.error('DEV_USER_PASSWORD is not set. Copy .env.example to .env first.')
  process.exit(1)
}

function localStatus() {
  const out = execFileSync('supabase', ['status', '-o', 'env'], {
    encoding: 'utf8',
    stdio: ['ignore', 'pipe', 'ignore'],
  })
  const env = {}
  for (const line of out.split('\n')) {
    const m = line.match(/^([A-Z0-9_]+)="?(.*?)"?$/)
    if (m) env[m[1]] = m[2]
  }
  return env
}

const { API_URL, SERVICE_ROLE_KEY } = localStatus()
if (!API_URL || !SERVICE_ROLE_KEY) {
  console.error('Could not read API_URL / SERVICE_ROLE_KEY from `supabase status -o env`. Is the stack running (pnpm db:start)?')
  process.exit(1)
}

const supabase = createClient(API_URL, SERVICE_ROLE_KEY, {
  auth: { autoRefreshToken: false, persistSession: false },
})

async function ensureUser(email, role) {
  const { data, error } = await supabase.auth.admin.listUsers({ perPage: 1000 })
  if (error) throw error
  let user = data.users.find((u) => u.email === email)
  if (user) {
    console.log(`user ${email} already exists`)
  } else {
    const created = await supabase.auth.admin.createUser({ email, password, email_confirm: true })
    if (created.error) throw created.error
    user = created.data.user
    console.log(`user ${email} created`)
  }
  const { error: roleError } = await supabase.from('profiles').update({ role }).eq('id', user.id)
  if (roleError) throw roleError
  return user
}

const admin = await ensureUser('admin@aywait.test', 'admin')
const passenger = await ensureUser('passenger@aywait.test', 'passenger')

// Incident dates are relative so they never fall in the future.
const daysAgo = (n) => new Date(Date.now() - n * 86400000).toISOString().slice(0, 10)
const reviewed = { status: 'published', submitted_by: admin.id, reviewed_by: admin.id, reviewed_at: new Date().toISOString() }

const fixtures = [
  {
    plate_display: 'ABC 1234', platform: 'move_it', categories: ['harassment', 'reckless_driving'],
    summary: 'Rider made unwanted comments and weaved through traffic at high speed.',
    incident_date: daysAgo(10), area: 'Makati',
    source_type: 'public_post', source_url: 'https://www.facebook.com/example/posts/1001', source_site: 'facebook', ...reviewed,
  },
  {
    plate_display: 'ABC 1234', platform: 'move_it', categories: ['harassment'],
    summary: 'Repeated unwanted messages after the trip ended.',
    incident_date: daysAgo(7), area: 'BGC',
    source_type: 'public_post', source_url: 'https://www.tiktok.com/@example/video/1002', source_site: 'tiktok', ...reviewed,
  },
  {
    plate_display: 'ABC 1234', platform: 'move_it', categories: ['route_deviation'],
    summary: 'Driver left the booked route and refused to turn back.',
    incident_date: daysAgo(4), area: 'Pasig',
    source_type: 'verified_booking', evidence_path: 'seed/abc1234-booking.png', ...reviewed,
  },
  {
    plate_display: 'XYZ 5678', platform: 'angkas', categories: ['overcharging'],
    summary: 'Asked for a much higher fare than the app showed.',
    incident_date: daysAgo(5), area: 'Quezon City',
    source_type: 'verified_booking', evidence_path: 'seed/xyz5678-booking.png', ...reviewed,
  },
  {
    plate_display: 'DEF 4321', platform: 'joyride', categories: ['unsafe_gear'],
    summary: 'No helmet provided for the passenger.',
    incident_date: daysAgo(3), area: 'Manila',
    source_type: 'verified_booking', evidence_path: 'seed/def4321-booking.png', status: 'pending', submitted_by: passenger.id,
  },
  {
    plate_display: 'GHI 7890', platform: 'grab', categories: ['reckless_driving'],
    summary: 'Ran a red light and braked hard several times.',
    incident_date: daysAgo(2), area: 'Mandaluyong',
    source_type: 'verified_booking', evidence_path: 'seed/ghi7890-booking.png', status: 'pending', submitted_by: passenger.id,
  },
]

const plates = ['ABC1234', 'XYZ5678', 'DEF4321', 'GHI7890']
const { count, error: countError } = await supabase
  .from('reports')
  .select('id', { count: 'exact', head: true })
  .in('plate', plates)
if (countError) throw countError

if (count > 0) {
  console.log(`fixture reports already exist (${count}), skipping`)
} else {
  const { error } = await supabase.from('reports').insert(fixtures)
  if (error) throw error
  console.log(`inserted ${fixtures.length} fixture reports`)
}
