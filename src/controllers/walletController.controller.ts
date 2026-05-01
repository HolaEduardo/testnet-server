import { Body, Controller, Get, Param, Post, Headers, Query } from '@nestjs/common';
import {WalletService} from "../services/walletServices/wallet.service";

@Controller('wallet')
export class WalletController {
  constructor(
    private readonly walletService: WalletService,
  ) {}


  @Get('me')
  async getTransactionStatus(@Headers('authorization') authHeader: string) {
    return await this.walletService.userConnectWithToken(authHeader, true);
  }
}
