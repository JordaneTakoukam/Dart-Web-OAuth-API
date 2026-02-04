# Frontend Integration Guide

This guide explains how to integrate your frontend application with the Auth API backend for social authentication.

## Overview

The Auth API provides OAuth authentication flows for Google, Apple, LinkedIn, and Facebook. Your frontend can integrate with these providers using two approaches:

1. **Popup/Window Flow**: Open a popup window to the auth endpoint
2. **Redirect Flow**: Redirect the entire browser window

## Base URL Configuration

Create a `.env` file in your frontend project:

```env
# Auth API Backend URL
VITE_AUTH_API_URL=http://localhost:8080
# or for React: REACT_APP_AUTH_API_URL=http://localhost:8080
# or for Next.js: NEXT_PUBLIC_AUTH_API_URL=http://localhost:8080
```

## Integration Methods

### Method 1: Popup Flow (Recommended)

This method opens a popup window for authentication and keeps your main app visible.

```javascript
// Example: Popup flow implementation
async function signInWithProvider(provider) {
  const apiUrl = import.meta.env.VITE_AUTH_API_URL; // or process.env.REACT_APP_AUTH_API_URL
  const authUrl = `${apiUrl}/auth/${provider}`;
  const callbackUrl = `${apiUrl}/auth/${provider}/callback`;

  return new Promise((resolve, reject) => {
    // Open popup
    const width = 500;
    const height = 600;
    const left = window.screen.width / 2 - width / 2;
    const top = window.screen.height / 2 - height / 2;

    const popup = window.open(
      authUrl,
      'Auth',
      `width=${width},height=${height},left=${left},top=${top}`
    );

    // Poll for popup close or message
    const checkPopup = setInterval(() => {
      if (popup.closed) {
        clearInterval(checkPopup);
        reject(new Error('Authentication cancelled'));
      }
    }, 1000);

    // Listen for messages from popup/callback
    window.addEventListener('message', function messageHandler(event) {
      // Verify origin for security
      if (event.origin !== new URL(apiUrl).origin) return;

      if (event.data.user) {
        clearInterval(checkPopup);
        window.removeEventListener('message', messageHandler);
        popup.close();
        resolve(event.data.user);
      }

      if (event.data.error) {
        clearInterval(checkPopup);
        window.removeEventListener('message', messageHandler);
        popup.close();
        reject(new Error(event.data.error));
      }
    });
  });
}

// Usage
try {
  const user = await signInWithProvider('google');
  console.log('Authenticated user:', user);
  // Store user data in your app state
} catch (error) {
  console.error('Auth failed:', error);
}
```

### Method 2: Redirect Flow

This method redirects the entire browser window.

```javascript
function signInWithRedirect(provider) {
  const apiUrl = import.meta.env.VITE_AUTH_API_URL;
  const authUrl = `${apiUrl}/auth/${provider}`;

  // Store return URL in session storage
  sessionStorage.setItem('auth_return_url', window.location.href);

  // Redirect to auth endpoint
  window.location.href = authUrl;
}

// In your callback handler (you'll need a route for this)
function handleAuthCallback() {
  const returnUrl = sessionStorage.getItem('auth_return_url');
  // Get user data from callback response or parse from URL
  // Then redirect back to your app
}
```

### Method 3: Direct Token Exchange (Advanced)

If you're using client-side SDKs and have an authorization code, exchange it directly:

```javascript
async function exchangeToken(provider, code, name = null) {
  const apiUrl = import.meta.env.VITE_AUTH_API_URL;

  const response = await fetch(`${apiUrl}/auth/token/${provider}`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ code, name }),
  });

  const data = await response.json();

  if (data.success) {
    return data.user;
  } else {
    throw new Error(data.error);
  }
}
```

## Provider-Specific Notes

### Google

**Client-Side SDK Option:**
You can also use Google's Identity Services SDK directly and exchange the token:

```html
<script src="https://accounts.google.com/gsi/client" async defer></script>
<script>
  function handleCredentialResponse(response) {
    // Send credential to your backend or exchange via Auth API
    console.log('Encoded JWT ID token: ' + response.credential);
  }
</script>

<div id="g_id_onload"
     data-client_id="YOUR_GOOGLE_CLIENT_ID"
     data-callback="handleCredentialResponse"
     data-auto_prompt="false">
</div>
<div class="g_id_signin"
     data-type="standard"
     data-size="large"
     data-theme="outline"
     data-text="sign_in_with"
     data-shape="rectangular"
     data-logo_alignment="left">
</div>
```

### Apple

Apple requires HTTPS in production. For local development, you may need to use a tunneling service like ngrok.

Apple only sends the user's name on the **first sign-in**. Subsequent sign-ins only return email and user ID.

```javascript
// Apple Sign In requires their SDK
// For web: https://developer.apple.com/sign-in-with-apple/
```

### LinkedIn

LinkedIn uses OpenID Connect. Make sure to request the correct scopes:

```
openid profile email
```

### Facebook

For production, you may need to use Facebook's JavaScript SDK:

```html
<script async defer crossorigin="anonymous" src="https://connect.facebook.net/en_US/sdk.js"></script>
<script>
  window.fbAsyncInit = function() {
    FB.init({
      appId: 'YOUR_FACEBOOK_APP_ID',
      cookie: true,
      xfbml: true,
      version: 'v18.0'
    });
  };

  function loginWithFacebook() {
    FB.login(function(response) {
      if (response.authResponse) {
        const accessToken = response.authResponse.accessToken;
        // Exchange token with your backend or use Auth API
      }
    }, {scope: 'email,public_profile'});
  }
</script>
```

## Response Data Format

Successful authentication returns:

```typescript
interface UserInfo {
  id: string;           // Provider-specific user ID
  email: string;        // User's email
  name?: string;        // Full name (if available)
  firstName?: string;   // First name (if available)
  lastName?: string;    // Last name (if available)
  pictureUrl?: string;  // Profile picture URL (if available)
  provider: string;     // 'google', 'apple', 'linkedin', or 'facebook'
  authenticatedAt: string; // ISO 8601 timestamp
}
```

## Storing User Data

Since the backend doesn't store user data, you'll need to manage the session on the frontend:

```javascript
// Using localStorage
localStorage.setItem('user', JSON.stringify(user));

// Using sessionStorage (cleared on browser close)
sessionStorage.setItem('user', JSON.stringify(user));

// Using cookies (httpOnly for security)
// Set via your backend or use js-cookie
```

## Example React Hook

```typescript
import { useState, useCallback } from 'react';

interface UserInfo {
  id: string;
  email: string;
  name?: string;
  firstName?: string;
  lastName?: string;
  pictureUrl?: string;
  provider: string;
  authenticatedAt: string;
}

export function useAuth() {
  const [user, setUser] = useState<UserInfo | null>(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const apiUrl = import.meta.env.VITE_AUTH_API_URL || 'http://localhost:8080';

  const signIn = useCallback(async (provider: 'google' | 'apple' | 'linkedin' | 'facebook') => {
    setLoading(true);
    setError(null);

    try {
      const authUrl = `${apiUrl}/auth/${provider}`;

      return new Promise<UserInfo>((resolve, reject) => {
        const width = 500;
        const height = 600;
        const left = window.screen.width / 2 - width / 2;
        const top = window.screen.height / 2 - height / 2;

        const popup = window.open(
          authUrl,
          'Auth',
          `width=${width},height=${height},left=${left},top=${top}`
        );

        if (!popup) {
          reject(new Error('Failed to open popup'));
          return;
        }

        const checkPopup = setInterval(() => {
          if (popup.closed) {
            clearInterval(checkPopup);
            reject(new Error('Authentication cancelled'));
          }
        }, 1000);

        window.addEventListener('message', function messageHandler(event) {
          if (event.origin !== new URL(apiUrl).origin) return;

          if (event.data.user) {
            clearInterval(checkPopup);
            window.removeEventListener('message', messageHandler);
            popup.close();
            const userData = event.data.user as UserInfo;
            setUser(userData);
            localStorage.setItem('user', JSON.stringify(userData));
            resolve(userData);
          }

          if (event.data.error) {
            clearInterval(checkPopup);
            window.removeEventListener('message', messageHandler);
            popup.close();
            reject(new Error(event.data.error));
          }
        });
      });
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Authentication failed');
      throw err;
    } finally {
      setLoading(false);
    }
  }, [apiUrl]);

  const signOut = useCallback(() => {
    setUser(null);
    localStorage.removeItem('user');
  }, []);

  // Restore session from storage
  useState(() => {
    const stored = localStorage.getItem('user');
    if (stored) {
      try {
        setUser(JSON.parse(stored));
      } catch (e) {
        localStorage.removeItem('user');
      }
    }
  });

  return { user, loading, error, signIn, signOut };
}
```

## Flutter Integration

For Flutter apps, use `url_launcher` and `webview_flutter`:

```dart
import 'package:url_launcher/url_launcher.dart';
import 'dart:convert';
import 'package:flutter/services.dart';

Future<UserInfo> signInWithGoogle() async {
  const apiUrl = String.fromEnvironment('AUTH_API_URL', defaultValue: 'http://localhost:8080');
  final authUrl = Uri.parse('$apiUrl/auth/google');

  if (await canLaunchUrl(authUrl)) {
    // Launch auth flow and handle callback
    await launchUrl(authUrl, mode: LaunchMode.externalApplication);
    // You'll need to implement deep linking for the callback
  }
  throw Exception('Could not launch auth flow');
}
```

## Security Best Practices

1. **Verify Origin**: Always verify the message origin in popup flows
2. **HTTPS**: Use HTTPS in production for all OAuth callbacks
3. **Token Storage**: Consider using httpOnly cookies via your backend
4. **CSRF Protection**: Implement state parameters for OAuth flows
5. **Error Handling**: Never expose sensitive error details to users

## Testing Locally

1. Start the Auth API backend
2. Update your frontend `.env` with the correct API URL
3. Ensure CORS is configured correctly on the backend
4. Test each provider with valid OAuth credentials

## Production Deployment

For production:

1. Set up a reverse proxy (nginx, Apache) with SSL
2. Update redirect URIs in OAuth provider consoles
3. Use environment variables for all sensitive data
4. Implement proper session management
5. Add rate limiting
6. Enable request logging

## Troubleshooting

### CORS Errors

- Verify `FRONTEND_URL` in backend `.env` matches your frontend URL
- Check that the backend is running and accessible

### Popup Blocked

- Ensure popup is triggered by direct user action (click event)
- Check browser popup settings

### Invalid Redirect URI

- Verify redirect URI matches exactly in OAuth provider console
- Check for trailing slashes in URLs

### Provider Not Enabled

- Verify all environment variables are set for the provider
- Check backend logs for configuration errors
