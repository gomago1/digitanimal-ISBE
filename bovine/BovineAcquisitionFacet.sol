// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.28;

import {BovineAcquisition} from './BovineAcquisition.sol';
import {IEIP2535Introspection} from '@red-isbe/isbe-contracts/contracts/proxies/eip2535/interfaces/IEIP2535Introspection.sol';
import {_BOVINE_AQUISITION_RESOLVER_KEY} from '../commons/commons.sol';

/// @title BovineAcquisitionFacet
/// @notice Facet del diamante 2535 para el módulo de adquisición de bovinos.
/// @dev Implementa la introspección EIP-2535 declarando los interface IDs, la clave
///      de negocio y los selectores que este facet aporta al diamante del cliente.
contract BovineAcquisitionFacet is BovineAcquisition, IEIP2535Introspection {
    /// @notice Devuelve los interface IDs ERC-165 implementados por este facet.
    /// @return interfaces_ Array con los interface IDs soportados.
    function interfacesIntrospection()
        external
        pure
        returns (bytes4[] memory interfaces_)
    {
        return _implementedInterfaces();
    }

    /// @notice Devuelve la clave de negocio que identifica a este facet en el resolver.
    /// @return businessId_ Clave de negocio del facet.
    function businessIdIntrospection()
        external
        pure
        override
        returns (bytes32 businessId_)
    {
        businessId_ = _BOVINE_AQUISITION_RESOLVER_KEY;
    }

    /// @notice Devuelve los selectores que este facet expone al diamante.
    /// @dev El orden replica el flujo lógico del módulo: configuración → registro
    ///      → adquisición → operación → lectura.
    /// @return selectors_ Array con los selectores expuestos.
    function selectorsIntrospection()
        external
        pure
        override
        returns (bytes4[] memory selectors_)
    {
        uint256 selectorsLength = 13;
        selectors_ = new bytes4[](selectorsLength);

        // Configuración
        selectors_[--selectorsLength] = this.setRega.selector;
        selectors_[--selectorsLength] = this.setAgeLimits.selector;

        // Registro
        selectors_[--selectorsLength] = this.registerAnimal.selector;

        // Adquisición
        selectors_[--selectorsLength] = this.proposeAcquisition.selector;
        selectors_[--selectorsLength] = this.approveAcquisition.selector;

        // Operación
        selectors_[--selectorsLength] = this.updateHolding.selector;
        selectors_[--selectorsLength] = this.retireAnimal.selector;

        // Lectura
        selectors_[--selectorsLength] = this.getAnimal.selector;
        selectors_[--selectorsLength] = this.animalExists.selector;
        selectors_[--selectorsLength] = this.getPendingAcquisition.selector;
        selectors_[--selectorsLength] = this.isRegaAllowed.selector;
        selectors_[--selectorsLength] = this.getAgeLimits.selector;
        selectors_[--selectorsLength] = this.getStatistics.selector;
    }
}
