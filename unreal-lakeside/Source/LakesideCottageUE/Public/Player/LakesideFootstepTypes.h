#pragma once

#include "CoreMinimal.h"
#include "LakesideFootstepTypes.generated.h"

/** Ground surface under the player's feet, drives footstep Foley selection. */
UENUM(BlueprintType)
enum class ELakesideFootstepSurface : uint8
{
	Grass UMETA(DisplayName = "Grass"),
	Wood UMETA(DisplayName = "Wood"),
	Stone UMETA(DisplayName = "Stone"),
	Water UMETA(DisplayName = "Water")
};
