// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.28;

/// @title IBovineAcquisition
/// @notice Interfaz del módulo de adquisición y trazabilidad de bovinos para ISBE.
/// @dev Define los tipos, errores, eventos y firmas externas que expone el
///      facet `BovineAcquisitionFacet` dentro del diamante 2535 del cliente.
interface IBovineAcquisition {
    // ============================================================
    // TIPOS
    // ============================================================

    /// @notice Estados posibles de un animal a lo largo de su ciclo de vida.
    enum Status {
        Registered,
        Acquired,
        Transferred,
        Retired
    }

    /// @notice Representa un animal y su trazabilidad.
    /// @param id Identificador alfanumérico del animal.
    /// @param birthDate Fecha de nacimiento (timestamp UNIX).
    /// @param originHoldingId REGA de la explotación de origen.
    /// @param destinationHoldingId REGA de la explotación de destino (vacío hasta que se transfiere).
    /// @param motherId Identificador de la madre (bytes32(0) si no aplica).
    /// @param breed Raza del animal codificada en bytes32.
    /// @param status Estado actual del animal.
    /// @param holder Titular actual del animal.
    /// @param exists Marca interna para distinguir registros no inicializados.
    struct Animal {
        bytes32 id;
        uint64 birthDate;
        bytes32 originHoldingId;
        bytes32 destinationHoldingId;
        bytes32 motherId;
        bytes32 breed;
        Status status;
        address holder;
        bool exists;
    }

    /// @notice Propuesta de adquisición pendiente de aprobación.
    /// @param buyer Dirección del comprador que propone la adquisición.
    /// @param destinationHoldingId REGA de destino propuesta.
    /// @param timestamp Momento en el que se registró la propuesta.
    struct Acquisition {
        address buyer;
        bytes32 destinationHoldingId;
        uint64 timestamp;
    }

    // ============================================================
    // ERRORES
    // ============================================================

    /// @notice El identificador del animal no es ASCII alfanumérico válido.
    error InvalidId(bytes32 id);

    /// @notice El identificador de la madre no es ASCII alfanumérico válido.
    error InvalidMotherId(bytes32 id);

    /// @notice La fecha de nacimiento es cero o está en el futuro.
    error InvalidBirthDate();

    /// @notice La REGA proporcionada no está habilitada en la lista blanca.
    error RegaNotAllowed(bytes32 rega);

    /// @notice La edad del animal queda fuera del rango permitido.
    error AgeOutOfRange(uint32 ageDays, uint16 minDays, uint16 maxDays);

    /// @notice Los límites de edad facilitados son inconsistentes (min > max).
    error LimitsInconsistent();

    /// @notice Ya existe un animal con ese identificador.
    error AnimalExists(bytes32 id);

    /// @notice No existe ningún animal con ese identificador.
    error AnimalNotFound(bytes32 id);

    /// @notice Ya existe una propuesta de adquisición pendiente para ese animal.
    error AcquisitionExists(bytes32 id);

    /// @notice No hay propuesta de adquisición pendiente para ese animal.
    error NoPendingAcquisition(bytes32 id);

    // ============================================================
    // EVENTOS
    // ============================================================

    /// @notice Se ha registrado un nuevo animal en el sistema.
    event AnimalRegistered(
        bytes32 indexed id,
        bytes32 indexed originHoldingId,
        uint64 birthDate,
        bytes32 motherId,
        bytes32 breed,
        address indexed registrador,
        address initialHolder,
        uint256 timestamp
    );

    /// @notice Se ha propuesto la adquisición de un animal.
    event AcquisitionProposed(
        bytes32 indexed id,
        address indexed buyer,
        bytes32 indexed destinationHoldingId,
        uint64 timestamp
    );

    /// @notice Se ha aprobado una adquisición previamente propuesta.
    event AcquisitionApproved(
        bytes32 indexed id,
        address indexed fromHolder,
        address indexed toHolder,
        bytes32 destinationHoldingId,
        uint256 timestamp
    );

    /// @notice Se ha actualizado la explotación destino de un animal.
    event HoldingUpdated(
        bytes32 indexed id,
        bytes32 fromHolding,
        bytes32 toHolding,
        uint256 timestamp
    );

    /// @notice Se ha retirado un animal del sistema.
    event AnimalRetired(
        bytes32 indexed id,
        address indexed by,
        uint256 timestamp
    );

    /// @notice Se ha habilitado o deshabilitado una REGA en la lista blanca.
    event RegaSet(
        bytes32 indexed rega,
        bool enabled,
        address indexed admin,
        uint256 timestamp
    );

    /// @notice Se han actualizado los límites de edad permitidos.
    event AgeLimitsSet(
        uint16 minDays,
        uint16 maxDays,
        address indexed admin,
        uint256 timestamp
    );

    // ============================================================
    // FUNCIONES DE CONFIGURACIÓN
    // ============================================================

    /// @notice Habilita o deshabilita una REGA en la lista blanca.
    /// @param rega Identificador REGA en bytes32.
    /// @param enabled true para permitir, false para rechazar.
    function setRega(bytes32 rega, bool enabled) external;

    /// @notice Define los límites de edad admitidos para aprobar adquisiciones.
    /// @param _minAgeDays Edad mínima en días.
    /// @param _maxAgeDays Edad máxima en días.
    function setAgeLimits(uint16 _minAgeDays, uint16 _maxAgeDays) external;

    // ============================================================
    // FUNCIONES DE REGISTRO
    // ============================================================

    /// @notice Registra un nuevo animal en el sistema.
    /// @param id Identificador alfanumérico del animal.
    /// @param birthDate Fecha de nacimiento (timestamp UNIX).
    /// @param originHoldingId REGA de la explotación de origen.
    /// @param motherId Identificador de la madre (bytes32(0) si no aplica).
    /// @param breed Raza del animal codificada en bytes32.
    /// @param initialHolder Titular inicial del animal.
    function registerAnimal(
        bytes32 id,
        uint64 birthDate,
        bytes32 originHoldingId,
        bytes32 motherId,
        bytes32 breed,
        address initialHolder
    ) external;

    // ============================================================
    // FUNCIONES DE ADQUISICIÓN
    // ============================================================

    /// @notice Propone la adquisición de un animal.
    /// @param id Identificador del animal.
    /// @param destinationHoldingId REGA de destino propuesta.
    function proposeAcquisition(bytes32 id, bytes32 destinationHoldingId) external;

    /// @notice Aprueba una propuesta de adquisición pendiente.
    /// @param id Identificador del animal.
    function approveAcquisition(bytes32 id) external;

    // ============================================================
    // FUNCIONES DE OPERACIÓN
    // ============================================================

    /// @notice Actualiza la explotación de destino de un animal.
    /// @param id Identificador del animal.
    /// @param newHoldingId Nueva REGA de destino.
    function updateHolding(bytes32 id, bytes32 newHoldingId) external;

    /// @notice Retira un animal del sistema.
    /// @param id Identificador del animal.
    function retireAnimal(bytes32 id) external;

    // ============================================================
    // FUNCIONES DE LECTURA
    // ============================================================

    /// @notice Devuelve la información completa de un animal.
    /// @param id Identificador del animal.
    /// @return Estructura completa del animal.
    function getAnimal(bytes32 id) external view returns (Animal memory);

    /// @notice Indica si existe un animal con el identificador dado.
    /// @param id Identificador del animal.
    /// @return true si el animal existe.
    function animalExists(bytes32 id) external view returns (bool);

    /// @notice Devuelve la propuesta de adquisición pendiente de un animal.
    /// @param id Identificador del animal.
    /// @return Estructura de adquisición pendiente (buyer = 0x0 si no existe).
    function getPendingAcquisition(bytes32 id) external view returns (Acquisition memory);

    /// @notice Indica si una REGA está permitida en la lista blanca.
    /// @param rega Código REGA.
    /// @return true si la REGA está habilitada.
    function isRegaAllowed(bytes32 rega) external view returns (bool);

    /// @notice Devuelve los límites de edad configurados.
    /// @return minDays Edad mínima en días.
    /// @return maxDays Edad máxima en días.
    function getAgeLimits() external view returns (uint16 minDays, uint16 maxDays);

    /// @notice Devuelve las estadísticas acumuladas del módulo.
    /// @return totalRegistered Total de animales registrados.
    /// @return totalApproved Total de adquisiciones aprobadas.
    function getStatistics() external view returns (uint256 totalRegistered, uint256 totalApproved);
}
