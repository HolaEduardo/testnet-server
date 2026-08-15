import { Injectable } from '@nestjs/common';

@Injectable()
class TokenService {
  private readonly ISSUER = 'https://auth.qorum.cl';
}

export default TokenService;
