// Simple Artifact type definition to avoid hardhat dependency
export interface Artifact {
  abi: any[];
  bytecode: string;
  contractName?: string;
}

export interface ArtifactsContractsInterface {
  deployArtifact: Artifact;
  bankArtifacts: Artifact;
  guardianArtifact: Artifact;
}

export interface ArtifactList {
  name: string;
  artifact: Artifact | null;
  args: any[] | null;
}
