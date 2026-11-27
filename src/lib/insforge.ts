import { createClient } from '@insforge/sdk'

const baseUrl = (import.meta.env.VITE_INSFORGE_API_URL as string | undefined)?.trim() || ''
const anonKey = (import.meta.env.VITE_INSFORGE_API_ANON_KEY as string | undefined)?.trim() || ''

export const insforge = createClient({ baseUrl, anonKey })

export const functionsUrl = baseUrl.includes('.insforge.app')
  ? baseUrl.replace('.us-west.', '.function2.')
  : `${baseUrl}/functions`
