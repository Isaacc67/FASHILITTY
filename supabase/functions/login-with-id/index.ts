import { withSupabase } from 'npm:@supabase/server@1'

type LoginBody = {
  institutionalId?: string
  password?: string
}

export default {
  fetch: withSupabase({ auth: 'publishable' }, async (request, context) => {
    if (request.method !== 'POST') {
      return Response.json({ error: 'Method not allowed.' }, { status: 405 })
    }

    let body: LoginBody
    try {
      body = await request.json()
    } catch {
      return Response.json({ error: 'Invalid request.' }, { status: 400 })
    }

    const institutionalId = body.institutionalId?.trim().toUpperCase()
    const password = body.password
    if (!institutionalId || !password) {
      return Response.json(
        { error: 'Student or staff ID and password are required.' },
        { status: 400 },
      )
    }

    const { data: profile, error: profileError } = await context.supabaseAdmin
      .from('profiles')
      .select('email')
      .eq('institutional_id', institutionalId)
      .maybeSingle()

    if (profileError) {
      return Response.json({ error: 'Unable to check this account.' }, { status: 500 })
    }
    if (!profile) {
      return Response.json({ error: 'The ID or password is incorrect.' }, { status: 401 })
    }

    const { data, error } = await context.supabaseAdmin.auth.signInWithPassword({
      email: profile.email,
      password,
    })

    if (error || !data.session) {
      return Response.json({ error: 'The ID or password is incorrect.' }, { status: 401 })
    }

    return Response.json({
      access_token: data.session.access_token,
      refresh_token: data.session.refresh_token,
    })
  }),
}
