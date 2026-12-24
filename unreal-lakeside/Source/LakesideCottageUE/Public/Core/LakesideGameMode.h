#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "LakesideGameMode.generated.h"

/**
 * Default game mode for Lakeside Cottage UE 5.9.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ALakesideGameMode : public AGameModeBase
{
	GENERATED_BODY()

public:
	ALakesideGameMode();
	virtual void RestartPlayer(AController* NewPlayer) override;
};
