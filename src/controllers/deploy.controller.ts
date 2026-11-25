import {
  Controller,
  Post,
  Body,
  Headers,
  BadRequestException,
} from '@nestjs/common';
import { DeployContractService } from '@linealqorum/nestjs/dist/services/deploy/deploy-contract.service';
import { WalletService } from '@linealqorum/nestjs/dist/services/wallet/wallet.service';
import { endPoints } from '../config/config';

const base = endPoints;

@Controller(base.deployments.base)
export class DeployController {
  constructor(
    private readonly deployContractService: DeployContractService,
    private readonly walletService: WalletService,
  ) {}

  @Post('/deploy')
  async deployThroughLinealDeployer(
    @Headers('authorization') authHeader: string,
    @Body('contractName') contractName: string,
    @Body('args') args: any[],
    @Body('saltSeed') saltSeed?: string,
    @Body('bundler_url') bundlerUrl?: string | undefined,
  ) {
    if (!authHeader) throw new BadRequestException('Authorization Bearer token is required');
    if (!contractName) throw new BadRequestException('contractName is required');
    const raw = authHeader.replace("Bearer ", "").trim().replace(/\s+/g, '');
    const [institutionId, secret] = raw.split("_");
    if (!institutionId || !secret) throw new BadRequestException('Invalid token format');
    const wallet = await this.walletService.userConnect(institutionId, secret, false, bundlerUrl);
    return await this.deployContractService.deployThroughLinealDeployer(
      wallet,
      contractName,
      args ?? [],
      saltSeed ?? '',
    );
  }
  @Post('v2/deploy')
  async deployThroughLinealDeployerV2(
    @Headers('authorization') authHeader: string,
    @Body('contractName') contractName: string,
    @Body('args') args: any[],
    @Body('saltSeed') saltSeed?: string,
  ) {
    if (!authHeader) throw new BadRequestException('Authorization Bearer token is required');
    if (!contractName) throw new BadRequestException('contractName is required');
    const raw = authHeader.replace("Bearer ", "").trim().replace(/\s+/g, '');
    const [institutionId, secret] = raw.split("_");
    if (!institutionId || !secret) throw new BadRequestException('Invalid token format');
    const wallet = await this.walletService.userConnectV2(institutionId, secret, false);
    return await this.deployContractService.deployThroughLinealDeployer(
      wallet,
      contractName,
      args ?? [],
      saltSeed ?? '',
    );
  }
}
