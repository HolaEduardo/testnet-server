import { Controller, Post, Body, Headers, BadRequestException } from '@nestjs/common';
import { DeploymentService } from '../services/deployService/deployment.service';
import { endPoints } from "../config/config";
import { WalletService } from "../services/walletServices/wallet.service";

const base = endPoints;
@Controller(base.deployments.base)
export class DeployController {

  constructor(
    private readonly deploymentService: DeploymentService,
    private readonly walletService: WalletService,
  ) { }

  /**
   * SEMILLA INSTITUCIONAL: Despliegue inicial vía EOA Server.
   * Ahora extrae la identidad del Header Authorization.
   */

  @Post('/deploy-contract')
  async deployEconomy(
    @Headers('authorization') authHeader: string,
    @Body('contractName') contractName: any,
    @Body('args') args: any,
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    const wallet = await this.walletService.userConnectWithEoa(authHeader);
    return await this.deploymentService.deploy(
      wallet,
      contractName,
      args
    );
  }
}
