import { type Hex } from 'viem';

export interface MintProfileDto {
  wallet: Hex;
  username: string;
}

export interface UpdateScoreDto {
  targetTokenId: number;
  dimensionName: string;
  delta: number;
  positive: boolean;
}

export interface AddDimensionDto {
  dimensionName: string;
}
