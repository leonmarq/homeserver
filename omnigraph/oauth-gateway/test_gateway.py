import tempfile
import unittest
from unittest.mock import AsyncMock, patch

from cryptography.fernet import Fernet
from fastmcp.server.auth import AccessToken, OAuthProxy
from starlette.testclient import TestClient

from server import ALLOWED_GITHUB_ID, OwnerGitHubProvider, create_app


class IdentityTests(unittest.IsolatedAsyncioTestCase):
    async def test_only_owner_is_admitted(self):
        provider = object.__new__(OwnerGitHubProvider)
        for subject, admitted in [(ALLOWED_GITHUB_ID, True), ("another-user", False), (None, False)]:
            identity = AccessToken(token="test", client_id="test", scopes=[], claims={"sub": subject})
            with patch.object(OAuthProxy, "verify_token", AsyncMock(return_value=identity)):
                self.assertEqual(await provider.verify_token("test") is not None, admitted)

    async def test_invalid_token_is_refused(self):
        provider = object.__new__(OwnerGitHubProvider)
        with patch.object(OAuthProxy, "verify_token", AsyncMock(return_value=None)):
            self.assertIsNone(await provider.verify_token("invalid"))


class HttpTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.secrets = {
            "github_client_id": "test-client",
            "github_client_secret": "test-secret",
            "storage_encryption_key": Fernet.generate_key().decode(),
            "jwt_signing_key": "test-signing-key" * 8,
            "upstream_agent_token": "test-upstream-token",
        }
        self.client = TestClient(
            create_app(self.secrets, self.directory.name), base_url="https://dyn.aiomvp.com"
        )
        self.client.__enter__()

    def tearDown(self):
        self.client.__exit__(None, None, None)
        self.directory.cleanup()

    def test_anonymous_mcp_requires_oauth(self):
        response = self.client.post("/web/mcp", json={"jsonrpc": "2.0", "id": 1, "method": "tools/list"})
        self.assertEqual(response.status_code, 401)
        self.assertIn("oauth-protected-resource/web/mcp", response.headers["www-authenticate"])

    def test_discovery_binds_resource_and_pkce(self):
        resource = self.client.get("/.well-known/oauth-protected-resource/web/mcp").json()
        self.assertEqual(resource["resource"], "https://dyn.aiomvp.com/web/mcp")
        auth = self.client.get("/.well-known/oauth-authorization-server").json()
        self.assertIn("S256", auth["code_challenge_methods_supported"])
        self.assertEqual(auth["authorization_endpoint"], "https://dyn.aiomvp.com/authorize")

    def test_other_redirect_destination_is_rejected(self):
        response = self.client.post("/register", json={
            "client_name": "Unapproved client", "redirect_uris": ["https://attacker.example/callback"],
            "grant_types": ["authorization_code"], "response_types": ["code"],
            "token_endpoint_auth_method": "none",
        })
        self.assertEqual(response.status_code, 400)

    def test_supported_web_clients_can_register(self):
        for redirect in ["https://chatgpt.com/connector/oauth/test-id", "https://claude.ai/api/mcp/auth_callback"]:
            response = self.client.post("/register", json={
                "client_name": "Test client", "redirect_uris": [redirect],
                "grant_types": ["authorization_code", "refresh_token"], "response_types": ["code"],
                "token_endpoint_auth_method": "none",
            })
            self.assertEqual(response.status_code, 201, response.text)


if __name__ == "__main__":
    unittest.main()
