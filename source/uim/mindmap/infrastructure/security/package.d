/// Security utilities: HTTP security headers and TLS context creation.
module uim.mindmap.infrastructure.security;

import vibe.http.server : HTTPServerResponse;
import vibe.stream.tls : createTLSContext, TLSContext, TLSContextKind;

void applySecurityHeaders(HTTPServerResponse res) @safe
{
    res.headers["X-Content-Type-Options"] = "nosniff";
    res.headers["X-Frame-Options"] = "SAMEORIGIN";
    res.headers["Referrer-Policy"] = "same-origin";
}

TLSContext createServerTlsContext(string certFile, string keyFile)
{
    auto ctx = createTLSContext(TLSContextKind.server);
    ctx.useCertificateChainFile(certFile);
    ctx.usePrivateKeyFile(keyFile);
    return ctx;
}
