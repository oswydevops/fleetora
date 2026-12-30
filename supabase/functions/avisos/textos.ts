// Lo que se lee en la pantalla bloqueada: solo el código del viaje, sin nombres, rutas ni motivos.
const textos: Record<string, Record<string, [string, string]>> = {
  es: {
    viajeAsignado: ['Viaje nuevo', 'Te asignaron el viaje {c}'],
    viajeCambiado: ['Viaje modificado', 'Cambiaron los datos del viaje {c}'],
    viajeRetirado: ['Viaje retirado', 'El viaje {c} ya no está a tu cargo'],
    viajeCancelado: ['Viaje cancelado', 'Se canceló el viaje {c}'],
    viajeAceptado: ['Viaje aceptado', 'El chofer aceptó el viaje {c}'],
    viajeRechazado: ['Viaje rechazado', 'El chofer rechazó el viaje {c}'],
    viajeIniciado: ['Viaje iniciado', 'El viaje {c} está en curso'],
    viajeLlegada: ['Llegada al destino', 'El viaje {c} llegó a su destino'],
    viajeEntregado: ['Viaje entregado', 'El viaje {c} está listo para revisar'],
    incidencia: ['Nueva incidencia', 'Hay una incidencia en el viaje {c}'],
    otro: ['Fleetora', 'Tienes un aviso nuevo'],
  },
  en: {
    viajeAsignado: ['New trip', 'You have been assigned trip {c}'],
    viajeCambiado: ['Trip updated', 'The details of trip {c} have changed'],
    viajeRetirado: ['Trip reassigned', 'You are no longer in charge of trip {c}'],
    viajeCancelado: ['Trip cancelled', 'Trip {c} was cancelled'],
    viajeAceptado: ['Trip accepted', 'The driver accepted trip {c}'],
    viajeRechazado: ['Trip declined', 'The driver declined trip {c}'],
    viajeIniciado: ['Trip started', 'Trip {c} is under way'],
    viajeLlegada: ['Arrived at destination', 'Trip {c} has reached its destination'],
    viajeEntregado: ['Trip delivered', 'Trip {c} is ready to review'],
    incidencia: ['New incident', 'There is an incident on trip {c}'],
    otro: ['Fleetora', 'You have a new notification'],
  },
  fr: {
    viajeAsignado: ['Nouveau trajet', 'Le trajet {c} vous a été attribué'],
    viajeCambiado: ['Trajet modifié', 'Les données du trajet {c} ont changé'],
    viajeRetirado: ['Trajet retiré', "Vous n'êtes plus chargé du trajet {c}"],
    viajeCancelado: ['Trajet annulé', 'Le trajet {c} a été annulé'],
    viajeAceptado: ['Trajet accepté', 'Le chauffeur a accepté le trajet {c}'],
    viajeRechazado: ['Trajet refusé', 'Le chauffeur a refusé le trajet {c}'],
    viajeIniciado: ['Trajet commencé', 'Le trajet {c} est en cours'],
    viajeLlegada: ['Arrivée à destination', 'Le trajet {c} est arrivé à destination'],
    viajeEntregado: ['Trajet livré', 'Le trajet {c} est prêt à être vérifié'],
    incidencia: ['Nouvel incident', 'Il y a un incident sur le trajet {c}'],
    otro: ['Fleetora', 'Vous avez une nouvelle notification'],
  },
}

export function componer(tipo: string, idioma: string, codigo: string) {
  const t = textos[idioma] ?? textos.es
  const [title, body] = t[tipo] ?? t.otro
  return { title, body: body.replace('{c}', () => codigo) }
}
