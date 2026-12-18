extends "res://src/guards/guard_type.gd"
## Guerrilla patrol (DESIGN §10): walks a data route with a rifle, checks noises and calls for
## help. All of that is the shared S5 behaviour; this type adds the model and the data route.


func type_name() -> String:
	return "guerrilla"
