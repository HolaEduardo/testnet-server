import * as crypto from 'crypto';
import * as fs from 'fs';
import * as path from 'path';

function generateKeys() {
  console.log('Generating RSA key pair...');
  const { publicKey, privateKey } = crypto.generateKeyPairSync('rsa', {
    modulusLength: 2048,
  });

  const privateKeyPem = privateKey.export({
    type: 'pkcs8',
    format: 'pem',
  });

  const publicKeyPem = publicKey.export({
    type: 'spki',
    format: 'pem',
  });

  const secretsDir = path.join(process.cwd(), 'secrets');
  if (!fs.existsSync(secretsDir)) {
    fs.mkdirSync(secretsDir);
  }

  fs.writeFileSync(path.join(secretsDir, 'private.key'), privateKeyPem);
  fs.writeFileSync(path.join(secretsDir, 'public.pem'), publicKeyPem);
  console.log('Keys saved to ./secrets/');

  // Export to JWK
  const jwk = publicKey.export({ format: 'jwk' });
  const jwks = {
    keys: [
      {
        ...jwk,
        kid: 'server-quorum-client-3',
        use: 'sig',
        alg: 'RS256',
      },
    ],
  };

  const wellKnownDir = path.join(process.cwd(), '.well-known');
  if (!fs.existsSync(wellKnownDir)) {
    fs.mkdirSync(wellKnownDir);
  }

  fs.writeFileSync(
    path.join(wellKnownDir, 'jwks.json'),
    JSON.stringify(jwks, null, 2),
  );
  console.log('JWKS saved to ./.well-known/jwks.json');
}

generateKeys();
