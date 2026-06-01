// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.28;

import {IBovineAcquisition} from './IBovineAcquisition.sol';
import {DidDocumentDetailedInternal} from '@red-isbe/isbe-contracts/contracts/identity/didregistry/DidDocumentDetailedInternal.sol';
import {_BOVINE_AQUISITION_STORAGE_POSITION} from '../commons/commons.sol';

/// @title BovineAcquisitionInternal
/// @notice Lógica interna del módulo de adquisición de bovinos.
/// @dev Pensado para ser extendido únicamente por la capa externa `BovineAcquisition`
///      y, en última instancia, por el facet `BovineAcquisitionFacet` del diamante 2535.
///      Hereda de `DidDocumentDetailedInternal` para reutilizar la cadena ISBE
///      (Common → AccessControlInternal, PauseInternalCommon, ERC165Internal, etc.).
abstract contract BovineAcquisitionInternal is DidDocumentDetailedInternal {
    // ============================================================
    // STORAGE
    // ============================================================

    /// @notice Estructura de almacenamiento del módulo (unstructured storage).
    /// @dev Se guarda en el slot único `_BOVINE_AQUISITION_STORAGE_POSITION`
    ///      calculado con keccak256 para evitar colisiones con otros facets del diamante.
    /// @param minAgeDays Edad mínima admitida para aprobar una adquisición (en días).
    /// @param maxAgeDays Edad máxima admitida para aprobar una adquisición (en días).
    /// @param animals Mapping de identificador a registro de animal.
    /// @param pendingAcquisitions Mapping de identificador a propuesta de adquisición pendiente.
    /// @param allowedREGA Lista blanca de REGA habilitadas.
    /// @param totalAnimalsRegistered Contador total de animales registrados.
    /// @param totalAcquisitionsApproved Contador total de adquisiciones aprobadas.
    struct BovineStorage {
        uint16 minAgeDays;
        uint16 maxAgeDays;
        mapping(bytes32 => IBovineAcquisition.Animal) animals;
        mapping(bytes32 => IBovineAcquisition.Acquisition) pendingAcquisitions;
        mapping(bytes32 => bool) allowedREGA;
        uint256 totalAnimalsRegistered;
        uint256 totalAcquisitionsApproved;
    }

    // ============================================================
    // FUNCIONES DE CONFIGURACIÓN
    // ============================================================

    /// @notice Habilita o deshabilita una REGA en la lista blanca.
    /// @param rega Identificador REGA en bytes32.
    /// @param enabled true para permitir, false para rechazar.
    function _setRega(bytes32 rega, bool enabled) internal {
        BovineStorage storage $ = _bovineStorage();
        $.allowedREGA[rega] = enabled;
        emit IBovineAcquisition.RegaSet(rega, enabled, msg.sender, block.timestamp);
    }

    /// @notice Define los límites de edad admitidos para aprobar adquisiciones.
    /// @param _minAgeDays Edad mínima en días.
    /// @param _maxAgeDays Edad máxima en días.
    function _setAgeLimits(uint16 _minAgeDays, uint16 _maxAgeDays) internal {
        if (_minAgeDays > _maxAgeDays) revert IBovineAcquisition.LimitsInconsistent();

        BovineStorage storage $ = _bovineStorage();
        $.minAgeDays = _minAgeDays;
        $.maxAgeDays = _maxAgeDays;

        emit IBovineAcquisition.AgeLimitsSet(_minAgeDays, _maxAgeDays, msg.sender, block.timestamp);
    }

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
    function _registerAnimal(
        bytes32 id,
        uint64 birthDate,
        bytes32 originHoldingId,
        bytes32 motherId,
        bytes32 breed,
        address initialHolder
    ) internal {
        BovineStorage storage $ = _bovineStorage();

        // Validaciones de entrada
        if (!_isAlnumAscii(id)) revert IBovineAcquisition.InvalidId(id);
        if (motherId != bytes32(0) && !_isAlnumAscii(motherId)) revert IBovineAcquisition.InvalidMotherId(motherId);
        if (birthDate == 0 || birthDate > block.timestamp) revert IBovineAcquisition.InvalidBirthDate();
        if (!$.allowedREGA[originHoldingId]) revert IBovineAcquisition.RegaNotAllowed(originHoldingId);
        if ($.animals[id].exists) revert IBovineAcquisition.AnimalExists(id);

        // Alta del animal
        $.animals[id] = IBovineAcquisition.Animal({
            id: id,
            birthDate: birthDate,
            originHoldingId: originHoldingId,
            destinationHoldingId: bytes32(0),
            motherId: motherId,
            breed: breed,
            status: IBovineAcquisition.Status.Registered,
            holder: initialHolder,
            exists: true
        });

        $.totalAnimalsRegistered++;

        emit IBovineAcquisition.AnimalRegistered(
            id,
            originHoldingId,
            birthDate,
            motherId,
            breed,
            msg.sender,
            initialHolder,
            block.timestamp
        );
    }

    // ============================================================
    // FUNCIONES DE ADQUISICIÓN
    // ============================================================

    /// @notice Crea una propuesta de adquisición pendiente para un animal.
    /// @param id Identificador del animal.
    /// @param destinationHoldingId REGA de destino propuesta.
    function _proposeAcquisition(bytes32 id, bytes32 destinationHoldingId) internal {
        BovineStorage storage $ = _bovineStorage();

        // Validaciones
        if (!$.animals[id].exists) revert IBovineAcquisition.AnimalNotFound(id);
        if ($.pendingAcquisitions[id].buyer != address(0)) revert IBovineAcquisition.AcquisitionExists(id);
        if (!$.allowedREGA[destinationHoldingId]) revert IBovineAcquisition.RegaNotAllowed(destinationHoldingId);

        // Registro de la propuesta
        $.pendingAcquisitions[id] = IBovineAcquisition.Acquisition({
            buyer: msg.sender,
            destinationHoldingId: destinationHoldingId,
            timestamp: uint64(block.timestamp)
        });

        emit IBovineAcquisition.AcquisitionProposed(id, msg.sender, destinationHoldingId, uint64(block.timestamp));
    }

    /// @notice Aprueba una propuesta de adquisición pendiente.
    /// @dev Valida que la edad del animal esté dentro del rango configurado, actualiza
    ///      el titular y la explotación de destino, y elimina la propuesta pendiente.
    /// @param id Identificador del animal.
    function _approveAcquisition(bytes32 id) internal {
        BovineStorage storage $ = _bovineStorage();

        // Validaciones
        if (!$.animals[id].exists) revert IBovineAcquisition.AnimalNotFound(id);

        IBovineAcquisition.Acquisition storage acq = $.pendingAcquisitions[id];
        if (acq.buyer == address(0)) revert IBovineAcquisition.NoPendingAcquisition(id);
        if (!$.allowedREGA[acq.destinationHoldingId]) revert IBovineAcquisition.RegaNotAllowed(acq.destinationHoldingId);

        // Validación de edad
        uint32 ageDays = _ageInDays($.animals[id].birthDate, uint64(block.timestamp));
        if (ageDays < $.minAgeDays || ageDays > $.maxAgeDays) {
            revert IBovineAcquisition.AgeOutOfRange(ageDays, $.minAgeDays, $.maxAgeDays);
        }

        // Aplicación del cambio de titularidad
        address fromHolder = $.animals[id].holder;
        $.animals[id].holder = acq.buyer;
        $.animals[id].destinationHoldingId = acq.destinationHoldingId;
        $.animals[id].status = IBovineAcquisition.Status.Acquired;
        $.totalAcquisitionsApproved++;

        emit IBovineAcquisition.AcquisitionApproved(
            id,
            fromHolder,
            acq.buyer,
            acq.destinationHoldingId,
            block.timestamp
        );

        // Limpieza de la propuesta
        delete $.pendingAcquisitions[id];
    }

    // ============================================================
    // FUNCIONES DE OPERACIÓN
    // ============================================================

    /// @notice Actualiza la explotación de destino de un animal ya registrado.
    /// @param id Identificador del animal.
    /// @param newHoldingId Nueva REGA de destino.
    function _updateHolding(bytes32 id, bytes32 newHoldingId) internal {
        BovineStorage storage $ = _bovineStorage();

        // Validaciones
        if (!$.animals[id].exists) revert IBovineAcquisition.AnimalNotFound(id);
        if (!$.allowedREGA[newHoldingId]) revert IBovineAcquisition.RegaNotAllowed(newHoldingId);

        bytes32 prevHolding = $.animals[id].destinationHoldingId;
        $.animals[id].destinationHoldingId = newHoldingId;
        $.animals[id].status = IBovineAcquisition.Status.Transferred;

        emit IBovineAcquisition.HoldingUpdated(id, prevHolding, newHoldingId, block.timestamp);
    }

    /// @notice Retira un animal del sistema.
    /// @dev Marca el animal como `Retired` y elimina cualquier propuesta pendiente asociada.
    /// @param id Identificador del animal.
    function _retireAnimal(bytes32 id) internal {
        BovineStorage storage $ = _bovineStorage();

        // Validaciones
        if (!$.animals[id].exists) revert IBovineAcquisition.AnimalNotFound(id);

        $.animals[id].status = IBovineAcquisition.Status.Retired;

        emit IBovineAcquisition.AnimalRetired(id, msg.sender, block.timestamp);

        // Limpieza de propuesta pendiente, si la hubiera
        delete $.pendingAcquisitions[id];
    }

    // ============================================================
    // FUNCIONES DE LECTURA
    // ============================================================

    /// @notice Devuelve la información completa de un animal.
    /// @param id Identificador del animal.
    /// @return Estructura completa del animal.
    function _getAnimal(bytes32 id) internal view returns (IBovineAcquisition.Animal memory) {
        BovineStorage storage $ = _bovineStorage();
        if (!$.animals[id].exists) revert IBovineAcquisition.AnimalNotFound(id);
        return $.animals[id];
    }

    /// @notice Indica si existe un animal con el identificador dado.
    /// @param id Identificador del animal.
    /// @return true si el animal existe.
    function _animalExists(bytes32 id) internal view returns (bool) {
        return _bovineStorage().animals[id].exists;
    }

    /// @notice Devuelve la propuesta de adquisición pendiente de un animal.
    /// @param id Identificador del animal.
    /// @return Estructura de adquisición pendiente (buyer = 0x0 si no existe).
    function _getPendingAcquisition(bytes32 id) internal view returns (IBovineAcquisition.Acquisition memory) {
        return _bovineStorage().pendingAcquisitions[id];
    }

    /// @notice Indica si una REGA está permitida en la lista blanca.
    /// @param rega Código REGA.
    /// @return true si la REGA está habilitada.
    function _isRegaAllowed(bytes32 rega) internal view returns (bool) {
        return _bovineStorage().allowedREGA[rega];
    }

    /// @notice Devuelve los límites de edad configurados.
    /// @return minDays Edad mínima en días.
    /// @return maxDays Edad máxima en días.
    function _getAgeLimits() internal view returns (uint16 minDays, uint16 maxDays) {
        BovineStorage storage $ = _bovineStorage();
        return ($.minAgeDays, $.maxAgeDays);
    }

    /// @notice Devuelve las estadísticas acumuladas del módulo.
    /// @return totalRegistered Total de animales registrados.
    /// @return totalApproved Total de adquisiciones aprobadas.
    function _getStatistics() internal view returns (uint256 totalRegistered, uint256 totalApproved) {
        BovineStorage storage $ = _bovineStorage();
        return ($.totalAnimalsRegistered, $.totalAcquisitionsApproved);
    }

    // ============================================================
    // FUNCIONES AUXILIARES
    // ============================================================

    /// @dev Valida que un bytes32 contenga únicamente ASCII alfanumérico
    ///      (0-9, A-Z, a-z) y los caracteres especiales permitidos ('-', '_', ':').
    /// @param v Valor a validar.
    /// @return true si el contenido es válido.
    function _isAlnumAscii(bytes32 v) internal pure returns (bool) {
        for (uint256 i = 0; i < 32; i++) {
            bytes1 c = v[i];
            if (c == 0x00) break; // Fin de cadena
            if (
                !((c >= 0x30 && c <= 0x39) || // 0-9
                  (c >= 0x41 && c <= 0x5A) || // A-Z
                  (c >= 0x61 && c <= 0x7A) || // a-z
                  c == 0x2D ||                // '-'
                  c == 0x5F ||                // '_'
                  c == 0x3A)                  // ':'
            ) {
                return false;
            }
        }
        return true;
    }

    /// @dev Calcula la edad en días entre dos timestamps UNIX.
    /// @param birth Fecha de nacimiento.
    /// @param nowTs Momento de referencia (habitualmente block.timestamp).
    /// @return Edad en días truncada a uint32.
    function _ageInDays(uint64 birth, uint64 nowTs) internal pure returns (uint32) {
        if (nowTs <= birth) return 0;
        unchecked {
            return uint32((nowTs - birth) / 1 days);
        }
    }

    // ============================================================
    // INTROSPECCIÓN ERC-165
    // ============================================================

    /// @notice Devuelve los interface IDs ERC-165 que implementa este facet.
    /// @dev Sobrescribe el método abstracto declarado en `ERC165Internal`.
    /// @return interfaces_ Array con los interface IDs soportados.
    function _implementedInterfaces()
        internal
        pure
        virtual
        override
        returns (bytes4[] memory interfaces_)
    {
        uint256 interfacesLength = 1;
        interfaces_ = new bytes4[](interfacesLength);
        interfaces_[--interfacesLength] = type(IBovineAcquisition).interfaceId;
    }

    // ============================================================
    // ACCESO AL STORAGE
    // ============================================================

    /// @dev Devuelve la referencia al storage del módulo en su slot dedicado.
    /// @return s Referencia a `BovineStorage` en el slot `_BOVINE_AQUISITION_STORAGE_POSITION`.
    function _bovineStorage() private pure returns (BovineStorage storage s) {
        bytes32 position = _BOVINE_AQUISITION_STORAGE_POSITION;
        // solhint-disable-next-line no-inline-assembly
        assembly {
            s.slot := position
        }
    }
}
