# Auth API - Supabase Auth Proxy

A Dart backend API that acts as a proxy for Supabase authentication. This API provides simplified endpoints for OAuth authentication and user management using Supabase.

## Features

- **Supabase Authentication Proxy**: Simplifies Supabase auth calls
- **OAuth Support**: Built-in Google OAuth (easily extensible)
- **User Info Endpoints**: Get user data from Supabase access tokens
- **Session Management**: Verify and manage user sessions
- **CORS Support**: Pre-configured for frontend integration

## Prerequisites

1. **Dart SDK** (>= 3.10.0)
2. **Supabase Project**: Create a free project at [supabase.com](https://supabase.com)

## Setup

### 1. Create a Supabase Project

1. Go to [https://supabase.com](https://supabase.com)
2. Create a new project
3. Go to **Project Settings** > **API**
4. Copy your `SUPABASE_URL` and `SUPABASE_ANON_KEY`

### 2. Configure Google OAuth in Supabase

1. In Supabase Dashboard, go to **Authentication** > **Providers**
2. Enable **Google** provider
3. Add your Google OAuth credentials (get them from [Google Cloud Console](https://console.cloud.google.com))
4. Add redirect URL: `http://localhost:3000/#/auth/callback`

### 3. Configure Environment Variables

Copy `.env.example` to `.env` and fill in your credentials:

```env
# API Configuration
PORT=8080
API_BASE_URL=http://localhost:8080
FRONTEND_URL=http://localhost:3000
OAUTH_REDIRECT_TO=http://localhost:3000/#/auth/callback

# Supabase Configuration
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_ANON_KEY=your_supabase_anon_key
SUPABASE_SERVICE_ROLE_KEY=your_supabase_service_role_key
```

### 4. Install Dependencies

```bash
dart pub get
```

### 5. Run the Server

```bash
dart run bin/server.dart
```

The server will start at `http://localhost:8080`

## API Endpoints

### Health Check

```http
GET /
GET /health
```

Returns API status and Supabase configuration status.

### Get Supabase OAuth URLs

```http
GET /auth/supabase/urls
```

Returns the OAuth URLs that the frontend should use for authentication.

**Response:**
```json
{
  "success": true,
  "supabase_url": "https://your-project.supabase.co",
  "oauth_urls": {
    "google": "https://your-project.supabase.co/auth/v1/authorize?provider=google&redirect_to=http%3A%2F%2Flocalhost%3A3000%2F%23%2Fauth%2Fcallback"
  },
  "redirect_to": "http://localhost:3000/#/auth/callback"
}
```

### Get User Info

```http
GET /auth/user?access_token=YOUR_ACCESS_TOKEN
```

Returns user information from Supabase using an access token.

**Response:**
```json
{
  "success": true,
  "user": {
    "id": "user-uuid",
    "email": "user@example.com",
    "name": "John Doe",
    "pictureUrl": "https://...",
    "provider": "google",
    "emailVerified": true
  }
}
```

### Verify Session

```http
GET /auth/session?access_token=YOUR_ACCESS_TOKEN
```

Verifies and returns session information.

### Logout

```http
POST /auth/logout
Content-Type: application/json

{
  "access_token": "YOUR_ACCESS_TOKEN"
}
```

## Project Structure

```
auth_api/
├── bin/
│   └── server.dart          # Main entry point
├── lib/
│   ├── config/
│   │   └── env_config.dart  # Environment configuration
│   └── routes/
│       └── auth_routes.dart # API routes
├── .env                     # Environment variables (create this)
└── .env.example             # Environment template
```

## Development

### Adding a New OAuth Provider

1. Enable the provider in Supabase Dashboard
2. Add the OAuth URL to the response in `_supabaseUrlsHandler`
3. Update frontend to use the new provider

### CORS Configuration

To allow requests from different origins, modify the `FRONTEND_URL` in `.env` and the CORS middleware in `bin/server.dart`.

## Troubleshooting

### Supabase Not Configured Error

If you see this error, make sure your `.env` file has valid `SUPABASE_URL` and `SUPABASE_ANON_KEY`.

### CORS Errors

Make sure `FRONTEND_URL` in `.env` matches your frontend's URL exactly.

## License

MIT
