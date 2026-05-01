import * as jwt from 'jsonwebtoken';
import fs from 'fs';

class Token {
  private privateKey: string;
  private readonly WEB3AUTH_CLIENT_ID =
    'BFsWNcLGnBBS7NHMI-iFBdVuaNOEoIkNsl9YRI4E6aD02bM__Ulgl9QfoXkqnvHLBsxHj0_Rg9RKEOK94vWzDkA';
  private readonly ISSUER =
    process.env.API_BASE_URL || 'https://auth.qorum.cl/token';

  constructor(privateKeyPath: string) {
    this.loadRSAKey(privateKeyPath);
  }

  private loadRSAKey(privateKeyPath: string) {
    this.privateKey = fs.readFileSync(privateKeyPath, 'utf8');
  }

  public getJWT(tokenId: string): string {
    return jwt.sign(
      {
        sub: `qorum:${tokenId}`,
        iat: Math.floor(Date.now() / 1000),
        jti: `${tokenId}-${Date.now()}`,
      },
      this.privateKey,
      {
        algorithm: 'RS256',
        issuer: this.ISSUER,
        audience: this.WEB3AUTH_CLIENT_ID,
        expiresIn: '1h',
        keyid: 'qorum',
      },
    );
  }
}

export default Token;
