import { Injectable } from '@nestjs/common';
import axios from 'axios';

@Injectable()
class TokenService {
  private readonly ISSUER = 'https://auth.qorum.cl';

  public async getJWT(tokenId: string) {
    return await axios.get(
      `${this.ISSUER}/.well-known/test-token?tokenId=${tokenId}`,
    );
  }
}

export default TokenService;
