import { PublicClientApplication } from "@azure/msal-browser";
import { AliasInfo } from "./types";

const apiUrl = process.env.REACT_APP_API_URL!;
const clientId = process.env.REACT_APP_CLIENT_ID!;
const scopes = [`api://${clientId}/user_impersonation`];

const msal = new PublicClientApplication({
  auth: {
    clientId,
    authority: `https://login.microsoftonline.com/${process.env.REACT_APP_TENANT_ID}`,
    redirectUri: window.location.origin,
  },
  cache: { cacheLocation: "localStorage" },
});

export const signIn = async (): Promise<boolean> => {
  await msal.handleRedirectPromise();
  if (msal.getAllAccounts().length > 0) {
    return true;
  }
  await msal.loginRedirect({ scopes });
  return false;
};

const request = async (init?: RequestInit) => {
  const account = msal.getAllAccounts()[0];
  let token: string;
  try {
    token = (await msal.acquireTokenSilent({ scopes, account })).accessToken;
  } catch (e) {
    await msal.acquireTokenRedirect({ scopes, account });
    throw e;
  }

  const response = await fetch(`${apiUrl}/aliases`, {
    ...init,
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
    },
  });
  if (!response.ok) {
    const body = await response.json().catch(() => undefined);
    throw new Error(body?.error?.message ?? `Request failed: ${response.status}`);
  }
  return response.json();
};

export const getAliases = (): Promise<Array<AliasInfo>> => request();

export const createAlias = (
  aliasName: string,
  email: string
): Promise<AliasInfo> =>
  request({ method: "POST", body: JSON.stringify({ aliasName, email }) });
