import { Controller, Post, Body, Headers, BadRequestException } from '@nestjs/common';
import { DeploymentService } from '../services/deployService/deployment.service';
import { endPoints } from "../config/config";
import { WalletService } from "../services/walletServices/wallet.service";
import { LinealIdentityService } from '../services/deployService/linealIdentity.service';

const base = endPoints;
@Controller(base.deployments.base)
export class DeployController {

  constructor(
    private readonly deploymentService: DeploymentService,
    private readonly linealIdentityService: LinealIdentityService,
    private readonly walletService: WalletService,
  ) { }

  /**
   * SEMILLA INSTITUCIONAL: Despliegue inicial vía EOA Server.
   * Ahora extrae la identidad del Header Authorization.
   */
  @Post(base.deployments.seedInfrastructure)
  async deploySeedInfrastructure(
    @Headers('authorization') authHeader: string,
    @Body('machines') machines: any,
    @Body('institutions') institutions: any,
    @Body('operators') operators: any,
  ) {
    console.log(machines);
    console.log(institutions);
    console.log(operators);
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    const wallet = await this.walletService.userConnectWithToken(authHeader);
    return await this.deploymentService.deploySeedInfrastructure(wallet, machines, institutions, operators);
  }

  @Post(base.deployments.deployIdentity)
  async deployIdentity(
    @Headers('authorization') authHeader: string,
    @Body('machines') machines: any,
    @Body('institutions') institutions: any,
    @Body('operators') operators: any,
    @Body('linealDeployerAddress') linealDeployerAddress: any,
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    const wallet = await this.walletService.userConnectWithToken(authHeader);
    return await this.linealIdentityService.deployLinealIdentity(wallet, machines, institutions, operators, linealDeployerAddress);
  }
  @Post('/create-identity')
  async createIdentity(
    @Headers('authorization') authHeader: string,
    @Body('machines') machines: any,
    @Body('institutions') institutions: any,
    @Body('operators') operators: any,
    @Body('requiredSignatures') requiredSignatures: any,
    @Body('factoryAddress') factoryAddress: any,
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    const wallet = await this.walletService.userConnectWithToken(authHeader);
    return await this.linealIdentityService.createLinealIdentity(wallet, machines, institutions, operators, requiredSignatures, factoryAddress);
  }

  @Post('/deploy-economy')
  async deployEconomy(
    @Headers('authorization') authHeader: string,
    @Body('coinName') coinName: string,
    @Body('coinSymbol') coinSymbol: string,
    @Body('institutionName') institutionName: string,
    @Body('usdcAddress') usdcAddress: string,
    @Body('machines') machines: any,
    @Body('institutions') institutions: any,
    @Body('operators') operators: any,
  ) {
    if (!authHeader) {
      throw new BadRequestException('Authorization Bearer token is required');
    }
    const wallet = await this.walletService.userConnectWithToken(authHeader);
    return await this.deploymentService.deployEconomySystem(
      wallet,
      coinName,
      coinSymbol,
      institutionName,
      usdcAddress,
      machines,
      institutions,
      operators
    );
  }
}
