# inventory

A new Flutter project.


## Setup

1. Copy `.env.example` to `.env` and fill the values (do NOT commit secrets to git):

```bash
cp .env.example .env
# Then edit .env and add your SUPABASE_URL and SUPABASE_ANON_KEY
```

2. Install dependencies:

```bash
flutter pub get
```

3. The app uses `flutter_dotenv` to load environment variables. In `lib/di.dart` we'll initialize Supabase using `SUPABASE_URL` and `SUPABASE_ANON_KEY`.

## Environment variables

- `SUPABASE_URL` - URL of your Supabase project (e.g. https://xxxx.supabase.co)
- `SUPABASE_ANON_KEY` - Public anon key for Supabase client (used for auth/anon operations)
- `SUPABASE_SERVICE_ROLE_KEY` - (Optional) Service role key for server operations
- `API_BASE_URL` - (Optional) Base URL for other APIs
- `APP_ENV` - `development` or `production`

Keep secrets out of version control. Use CI/CD secret store for production keys.
