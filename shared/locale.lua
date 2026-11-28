Locales = {
    open_garage      = 'Open Garage',
    open_impound     = 'Open Impound',
    store_vehicle    = 'Store Vehicle',
    no_access        = 'You do not have access to this garage.',
    not_owner        = 'You do not own this vehicle.',
    not_in_garage    = 'This vehicle is not currently in a garage.',
    not_impounded    = 'This vehicle is not impounded.',
    already_out      = 'This vehicle is already out in the city.',
    wrong_garage     = 'This vehicle is parked in another garage.',
    already_here     = 'This vehicle is already in this garage.',
    no_spawn         = 'All parking spots are occupied, please wait.',
    spawn_failed     = 'Failed to spawn the vehicle.',
    no_money         = 'Not enough money! ($%s)',
    vehicle_out      = '%s has been taken out.',
    vehicle_stored   = 'Vehicle stored successfully.',
    transferred      = 'Vehicle transferred here. (-$%s)',
    impound_paid     = 'Vehicle released from impound. (-$%s)',
    wrong_type       = 'This vehicle type cannot be parked here.',
    too_far          = 'You are too far away.',
    renamed          = 'Vehicle renamed.',
    located          = 'Vehicle location marked on your GPS.',
    impound_marked   = 'Nearest impound marked on your GPS.',
    not_found        = 'Vehicle could not be found in the city.',
    busy             = 'Please wait a moment...',
    error            = 'An error occurred, please try again.',
    invalid_model    = 'Unknown vehicle model.',
    not_driver       = 'You must be in the driver seat.',
    no_vehicle       = 'No vehicle nearby.',
    admin_given      = 'Vehicle given: %s (%s)',
    admin_received   = 'You received a new vehicle: %s',
    unknown          = 'Unknown'
}

function L(key, ...)
    local str = Locales[key] or key
    if select('#', ...) > 0 then
        return str:format(...)
    end
    return str
end
