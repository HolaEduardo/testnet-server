import * as crypto from 'crypto';
import * as fs from 'fs';
import * as path from 'path';

console.log('🔑 Generating RSA key pair...\n');

const { publicKey, privateKey } = crypto.generateKeyPairSync('rsa', {
    modulusLength: 2048,
});

const privateKeyPem = privateKey.export({
    type: 'pkcs8',
    format: 'pem',
}) as string;

const publicKeyPem = publicKey.export({
    type: 'spki',
    format: 'pem',
}) as string;

// Crear directorio secrets
const secretsDir = path.join(process.cwd(), 'secrets');
if (!fs.existsSync(secretsDir)) {
    fs.mkdirSync(secretsDir);
    console.log('📁 Created secrets/ directory');
}

// Guardar clave privada
fs.writeFileSync(path.join(secretsDir, 'private.key'), privateKeyPem);
console.log('✅ Private key saved to secrets/private.key');

// Guardar clave pública
fs.writeFileSync(path.join(secretsDir, 'public.pem'), publicKeyPem);
console.log('✅ Public key saved to secrets/public.pem\n');

// Exportar a JWK
const jwk = publicKey.export({ format: 'jwk' });
const jwks = {
    keys: [
        {
            ...jwk,
            kid: 'server-wallet-key',
            use: 'sig',
            alg: 'RS256',
        },
    ],
};

// Crear directorio .well-known
const wellKnownDir = path.join(process.cwd(), '.well-known');
if (!fs.existsSync(wellKnownDir)) {
    fs.mkdirSync(wellKnownDir);
    console.log('📁 Created .well-known/ directory');
}

// Guardar JWKS
fs.writeFileSync(
    path.join(wellKnownDir, 'jwks.json'),
    JSON.stringify(jwks, null, 2)
);
console.log('✅ JWKS saved to .well-known/jwks.json\n');

console.log('🎉 Key generation completed!\n');
console.log('⚠️  IMPORTANT: Update your .env file:');
console.log('   API_BASE_URL=http://localhost:4001');
console.log('\n   This URL must be publicly accessible for Web3Auth to validate tokens.');
console.log('   For local development, you can use a tunnel service like ngrok or pinggy.\n');
