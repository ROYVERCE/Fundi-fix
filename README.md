# Fundi Fix

A bilingual Swahili/English technician marketplace for Dar es Salaam. Fundis can submit profiles publicly; listings remain private until an administrator approves them.

## Stack

- Next.js App Router + TypeScript
- Tailwind CSS
- Supabase Auth, Postgres and Row Level Security
- Zod validation

## Setup

1. Install dependencies with `npm install`.
2. Copy `.env.example` to `.env.local` and configure Supabase.
3. Run `supabase/schema.sql` in the Supabase SQL Editor.
4. Create an admin user in Supabase Auth, then add their user ID to `public.admins`.
5. Run `npm run dev`.

Public fundi submissions are pending by default. Only admins can approve and publish listings. Never expose the Supabase service-role key in client code.
