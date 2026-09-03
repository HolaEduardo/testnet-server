"use strict";
var __createBinding = (this && this.__createBinding) || (Object.create ? (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    var desc = Object.getOwnPropertyDescriptor(m, k);
    if (!desc || ("get" in desc ? !m.__esModule : desc.writable || desc.configurable)) {
      desc = { enumerable: true, get: function() { return m[k]; } };
    }
    Object.defineProperty(o, k2, desc);
}) : (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    o[k2] = m[k];
}));
var __setModuleDefault = (this && this.__setModuleDefault) || (Object.create ? (function(o, v) {
    Object.defineProperty(o, "default", { enumerable: true, value: v });
}) : function(o, v) {
    o["default"] = v;
});
var __importStar = (this && this.__importStar) || (function () {
    var ownKeys = function(o) {
        ownKeys = Object.getOwnPropertyNames || function (o) {
            var ar = [];
            for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k)) ar[ar.length] = k;
            return ar;
        };
        return ownKeys(o);
    };
    return function (mod) {
        if (mod && mod.__esModule) return mod;
        var result = {};
        if (mod != null) for (var k = ownKeys(mod), i = 0; i < k.length; i++) if (k[i] !== "default") __createBinding(result, mod, k[i]);
        __setModuleDefault(result, mod);
        return result;
    };
})();
Object.defineProperty(exports, "__esModule", { value: true });
const crypto = __importStar(require("crypto"));
const fs = __importStar(require("fs"));
const path = __importStar(require("path"));
console.log('🔑 Generating RSA key pair...\n');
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
    console.log('📁 Created secrets/ directory');
}
fs.writeFileSync(path.join(secretsDir, 'private.key'), privateKeyPem);
console.log('✅ Private key saved to secrets/private.key');
fs.writeFileSync(path.join(secretsDir, 'public.pem'), publicKeyPem);
console.log('✅ Public key saved to secrets/public.pem\n');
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
const wellKnownDir = path.join(process.cwd(), '.well-known');
if (!fs.existsSync(wellKnownDir)) {
    fs.mkdirSync(wellKnownDir);
    console.log('📁 Created .well-known/ directory');
}
fs.writeFileSync(path.join(wellKnownDir, 'jwks.json'), JSON.stringify(jwks, null, 2));
console.log('✅ JWKS saved to .well-known/jwks.json\n');
console.log('🎉 Key generation completed!\n');
console.log('⚠️  IMPORTANT: Update your .env file:');
console.log('   API_BASE_URL=http://localhost:4001');
console.log('\n   This URL must be publicly accessible for Web3Auth to validate tokens.');
console.log('   For local development, you can use a tunnel service like ngrok or pinggy.\n');
//# sourceMappingURL=generate-keys.js.map