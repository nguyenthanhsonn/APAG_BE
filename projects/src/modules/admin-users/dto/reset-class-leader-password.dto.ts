import { IsString, MinLength } from 'class-validator';

export class ResetClassLeaderPasswordDto {
  @IsString()
  @MinLength(8)
  newPassword: string;
}
