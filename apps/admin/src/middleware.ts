import { createServerClient } from '@supabase/ssr';
import { NextRequest, NextResponse } from 'next/server';

export async function middleware(request: NextRequest) {
  const nonce = btoa(crypto.randomUUID());
  const dev = process.env.NODE_ENV === 'development';
  const policy = [
    "default-src 'self'",
    `script-src 'self' 'nonce-${nonce}' 'strict-dynamic'${dev ? " 'unsafe-eval'" : ''}`,
    "style-src 'self' 'unsafe-inline'",
    "img-src 'self' https: blob: data:",
    "font-src 'self' data:",
    `connect-src 'self' ${new URL(process.env.NEXT_PUBLIC_SUPABASE_URL!).origin} ${new URL(process.env.NEXT_PUBLIC_SUPABASE_URL!).origin.replace(/^http/, 'ws')}`,
    "frame-ancestors 'none'", "object-src 'none'", "base-uri 'self'", "form-action 'self'",
  ].join('; ');
  const headers = new Headers(request.headers);
  headers.set('Content-Security-Policy', policy);
  const client = createServerClient(process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY!, {
      cookies: {
        getAll: () => request.cookies.getAll(),
        setAll(cookies) {
          for (const { name, value, options } of cookies) {
            request.cookies.set(name, value);
            cookieUpdates.set(name, value, options);
          }
        },
      },
    });
  const cookieUpdates = NextResponse.next().cookies;
  let allowed = request.nextUrl.pathname === '/login';
  if (!allowed) {
    const { data: { user } } = await client.auth.getUser();
    if (user) allowed = (await client.rpc('is_admin_user')).data === true;
  }
  headers.set('cookie', request.cookies.toString());
  const response = allowed
    ? NextResponse.next({ request: { headers } })
    : NextResponse.redirect(new URL('/login', request.url));
  for (const cookie of cookieUpdates.getAll()) response.cookies.set(cookie);
  response.headers.set('Content-Security-Policy', policy);
  response.headers.set('Cache-Control', 'private, no-store');
  return response;
}

export const config = { matcher: ['/((?!api/|_next/static/|_next/image/|favicon.ico$).*)'] };
